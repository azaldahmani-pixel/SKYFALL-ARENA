extends Node3D
# Une partie : largage, butin, zone qui rétrécit, dernier survivant.

const Model := preload("res://scripts/model.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Island := preload("res://scripts/island.gd")
const Player := preload("res://scripts/player.gd")
const Bot := preload("res://scripts/bot.gd")
const Hud := preload("res://scripts/hud.gd")

const BOTS := 14
# [attente, durée du rétrécissement, rayon final, dégâts par seconde]
const PHASES := [
    [40.0, 25.0, 62.0, 2.0],
    [30.0, 22.0, 40.0, 4.0],
    [25.0, 20.0, 22.0, 7.0],
    [20.0, 18.0, 9.0, 10.0],
    [15.0, 18.0, 0.0, 15.0],
]
const NAMES := ["Nova", "Orion", "Zéphyr", "Blaze", "Kira", "Vortex", "Luna", "Titan", "Echo", "Raven", "Pixel", "Atlas", "Comète", "Shadow", "Neko", "Drako"]

var island: Island
var player: Player
var hud: Hud
var fighters: Array[Node3D] = []
var loots: Array[Dictionary] = []
var finished := false
var elapsed := 0.0

var zone_center := Vector2.ZERO
var zone_radius := 100.0
var next_center := Vector2.ZERO
var next_radius := 62.0
var zone_wait := 40.0
var shrinking := false
var phase := 0

var _from_center := Vector2.ZERO
var _from_radius := 100.0
var _zone_mesh := MeshInstance3D.new()
var _zone_tick := 0.0
var _ui_audio := AudioStreamPlayer.new()
var _loot_meshes := {}


static func make_world(parent: Node3D) -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    var sky := Sky.new()
    var sky_mat := ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color(0.05, 0.16, 0.42)
    sky_mat.sky_horizon_color = Color(0.42, 0.78, 0.95)
    sky_mat.ground_horizon_color = Color(0.42, 0.78, 0.95)
    sky_mat.ground_bottom_color = Color(0.2, 0.42, 0.72)
    sky.sky_material = sky_mat
    env.background_mode = Environment.BG_SKY
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.6, 0.75, 1.0)
    env.ambient_light_energy = 0.5
    world.environment = env
    parent.add_child(world)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -35, 0)
    sun.light_color = Color(1.0, 0.95, 0.85)
    sun.light_energy = 0.95
    # Les ombres coûtent trop cher sur un petit téléphone
    sun.shadow_enabled = not OS.has_feature("mobile")
    sun.directional_shadow_max_distance = 70.0
    parent.add_child(sun)


func _ready() -> void:
    randomize()
    make_world(self)
    add_child(_ui_audio)
    island = Island.new()
    add_child(island)
    island.build()
    _make_clouds()
    _make_zone()
    _spawn_loot()
    _spawn_fighters()
    var layer := CanvasLayer.new()
    add_child(layer)
    hud = Hud.new()
    hud.game = self
    player.hud = hud
    layer.add_child(hud)
    add_child(player)
    _plan_zone()


func _spawn_fighters() -> void:
    var names := NAMES.duplicate()
    names.shuffle()
    var start := randf() * TAU
    for i in BOTS + 1:
        var fighter: Node3D = Player.new() if i == 0 else Bot.new()
        var color := Color(0.1, 0.75, 1.0) if i == 0 else Color.from_hsv(0.82 + i * 0.41 / BOTS, 0.75, 0.95)
        fighter.setup(self, "Toi" if i == 0 else names[i - 1], color)
        var a := start + float(i) / (BOTS + 1) * TAU
        fighter.position = Vector3(cos(a) * 58.0, 62.0 + randf() * 8.0, sin(a) * 58.0)
        fighter.rotation.y = atan2(cos(a), sin(a))
        fighter.died.connect(_on_died)
        fighters.append(fighter)
        if i == 0:
            player = fighter
        else:
            add_child(fighter)


func _spawn_loot() -> void:
    var spots := island.loot_spots
    for i in spots.size():
        # La tour centrale contient les meilleures armes
        if spots[i].y > 20.0:
            _add_loot(spots[i], "arme", randi_range(2, 3))
            continue
        var roll := randf()
        if roll < 0.55:
            var value := 1
            if roll < 0.08:
                value = 3
            elif roll < 0.26:
                value = 2
            _add_loot(spots[i], "arme", value)
        elif roll < 0.8:
            _add_loot(spots[i], "bouclier", 0)
        else:
            _add_loot(spots[i], "soin", 0)


func _add_loot(pos: Vector3, kind: String, value: int) -> void:
    var key := kind + str(value)
    if not _loot_meshes.has(key):
        var mesh := BoxMesh.new()
        var color := Color(0.2, 0.5, 1.0)
        mesh.size = Vector3(0.55, 0.55, 0.55)
        if kind == "arme":
            color = Player.WEAPONS[value]["color"]
            mesh.size = Vector3(0.2, 0.3, 1.3)
        elif kind == "soin":
            color = Color(0.25, 1.0, 0.5)
        mesh.material = Model.material(color, 1.4)
        _loot_meshes[key] = mesh
    var node := MeshInstance3D.new()
    node.mesh = _loot_meshes[key]
    node.position = pos + Vector3(0, 0.9, 0)
    node.visibility_range_end = 60.0
    add_child(node)
    loots.append({"node": node, "pos": pos, "kind": kind, "value": value})


func _useful(fighter: Node3D, loot: Dictionary) -> bool:
    match loot["kind"]:
        "arme": return loot["value"] > fighter.weapon
        "bouclier": return fighter.shield < 100.0
    return fighter.health < 100.0


func nearest_loot(fighter: Node3D, reach: float) -> Vector3:
    var best := reach
    var found := Vector3.INF
    for loot in loots:
        var pos: Vector3 = loot["pos"]
        var gap := pos.distance_to(fighter.global_position)
        if gap < best and absf(pos.y - fighter.global_position.y) < 4.0 and _useful(fighter, loot) and not is_outside(pos):
            best = gap
            found = pos
    return found


func random_point(radius: float) -> Vector3:
    var p := next_center + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * radius
    p = p.limit_length(74.0)
    return Vector3(p.x, 0, p.y)


func is_outside(pos: Vector3) -> bool:
    return Vector2(pos.x, pos.z).distance_to(zone_center) > zone_radius


func alive_count() -> int:
    var count := 0
    for fighter in fighters:
        if fighter.alive:
            count += 1
    return count


func _physics_process(delta: float) -> void:
    elapsed += delta
    for i in range(loots.size() - 1, -1, -1):
        var loot := loots[i]
        for fighter in fighters:
            if fighter.alive and fighter.global_position.distance_squared_to(loot["pos"]) < 2.6 and fighter.collect(loot["kind"], loot["value"]):
                if fighter == player:
                    hud.toast(_loot_name(loot))
                loot["node"].queue_free()
                loots.remove_at(i)
                break
    if not finished:
        _update_zone(delta)


func _process(delta: float) -> void:
    for loot in loots:
        loot["node"].rotation.y += delta * 2.0


func _loot_name(loot: Dictionary) -> String:
    match loot["kind"]:
        "arme": return Player.WEAPONS[loot["value"]]["name"]
        "bouclier": return "+50 bouclier"
    return "+50 vie"


func _plan_zone() -> void:
    var plan: Array = PHASES[phase]
    zone_wait = plan[0]
    next_radius = plan[2]
    shrinking = false
    _from_center = zone_center
    _from_radius = zone_radius
    var room := maxf(0.0, minf(zone_radius, 90.0) - next_radius)
    next_center = zone_center + Vector2.from_angle(randf() * TAU) * randf() * room * 0.7
    next_center = next_center.limit_length(maxf(0.0, 72.0 - next_radius * 0.6))


func _update_zone(delta: float) -> void:
    zone_wait -= delta
    if shrinking:
        var t := clampf(1.0 - zone_wait / float(PHASES[phase][1]), 0.0, 1.0)
        zone_center = _from_center.lerp(next_center, t)
        zone_radius = lerpf(_from_radius, next_radius, t)
        if zone_wait <= 0.0:
            if phase < PHASES.size() - 1:
                phase += 1
                _plan_zone()
            else:
                zone_wait = 0.0
    elif zone_wait <= 0.0:
        shrinking = true
        zone_wait = PHASES[phase][1]
        hud.toast("La zone rétrécit !")
        play_ui("zone")
    _zone_mesh.position = Vector3(zone_center.x, 30, zone_center.y)
    _zone_mesh.scale = Vector3(maxf(zone_radius, 0.05), 1, maxf(zone_radius, 0.05))
    _zone_tick += delta
    if _zone_tick >= 1.0:
        _zone_tick -= 1.0
        for fighter in fighters.duplicate():
            if fighter.alive and is_outside(fighter.global_position):
                fighter.take_damage(PHASES[phase][3], null)


func _on_died(fighter: Node3D, killer: Node3D) -> void:
    if fighter.global_position.y > -20.0 and fighter.weapon > 0:
        _add_loot(fighter.global_position, "arme", fighter.weapon)
    if killer:
        hud.feed("%s élimine %s" % [killer.display_name, fighter.display_name])
    else:
        hud.feed("%s est éliminé" % fighter.display_name)
    var left := alive_count()
    if fighter == player:
        hud.show_end(false, left + 1)
    elif left <= 1 and player.alive:
        finished = true
        play_ui("victoire")
        hud.show_end(true, 1)
    if left <= 1:
        finished = true


func play_ui(id: String) -> void:
    _ui_audio.stream = Sfx.get_sound(id)
    _ui_audio.play()


func show_tracer(from: Vector3, to: Vector3, color: Color) -> void:
    var length := from.distance_to(to)
    if length < 0.5:
        return
    var node := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.05, 0.05, length)
    mesh.material = _glass(color, 0.85)
    node.mesh = mesh
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)
    var up := Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT
    node.look_at_from_position((from + to) / 2.0, to, up)
    get_tree().create_timer(0.06).timeout.connect(node.queue_free)


func show_wave(pos: Vector3, radius: float) -> void:
    var node := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 1.0
    mesh.height = 2.0
    mesh.radial_segments = 24
    mesh.rings = 12
    var mat := _glass(Color(0.2, 0.85, 1.0), 0.45)
    mesh.material = mat
    node.mesh = mesh
    node.position = pos + Vector3(0, 0.6, 0)
    node.scale = Vector3.ONE * 0.3
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)
    var tween := create_tween().set_parallel()
    tween.tween_property(node, "scale", Vector3.ONE * radius, 0.35).set_ease(Tween.EASE_OUT)
    tween.tween_property(mat, "albedo_color:a", 0.0, 0.4)
    tween.chain().tween_callback(node.queue_free)


func _glass(color: Color, alpha: float) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat.albedo_color = Color(color, alpha)
    return mat


func _make_zone() -> void:
    var mesh := CylinderMesh.new()
    mesh.top_radius = 1.0
    mesh.bottom_radius = 1.0
    mesh.height = 160.0
    mesh.radial_segments = 64
    mesh.rings = 1
    mesh.cap_top = false
    mesh.cap_bottom = false
    mesh.material = _glass(Color(0.55, 0.2, 1.0), 0.28)
    _zone_mesh.mesh = mesh
    _zone_mesh.scale = Vector3(100, 1, 100)
    _zone_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(_zone_mesh)


func _make_clouds() -> void:
    var multi := MultiMesh.new()
    multi.transform_format = MultiMesh.TRANSFORM_3D
    var puff := SphereMesh.new()
    puff.radial_segments = 10
    puff.rings = 5
    puff.material = Model.material(Color(0.9, 0.96, 1.0), 0.25)
    multi.mesh = puff
    multi.instance_count = 90
    for i in 30:
        var a := randf() * TAU
        var center := Vector3(cos(a), 0, sin(a)) * randf_range(120, 260) + Vector3(0, randf_range(-60, 15), 0)
        for k in 3:
            var size := Vector3(randf_range(14, 26), randf_range(5, 8), randf_range(12, 20))
            multi.set_instance_transform(i * 3 + k, Transform3D(Basis.from_scale(size), center + Vector3(k * 9 - 9, randf() * 3, randf() * 8)))
    var node := MultiMeshInstance3D.new()
    node.multimesh = multi
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)
