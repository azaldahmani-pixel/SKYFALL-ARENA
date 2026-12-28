extends Node3D
# Une partie : Battle Royale ou manches par équipes.

const Kit := preload("res://scripts/kit.gd")
const Items := preload("res://scripts/items.gd")
const Sounds := preload("res://scripts/sounds.gd")
const SkyMaker := preload("res://scripts/sky.gd")
const Island := preload("res://scripts/island.gd")
const Player := preload("res://scripts/player.gd")
const Bot := preload("res://scripts/bot.gd")
const Hud := preload("res://scripts/hud.gd")
const Save := preload("res://scripts/save.gd")
const Skins := preload("res://scripts/skins.gd")
const Gliders := preload("res://scripts/gliders.gd")

const ROYALE_SIZE := 20
const ROUNDS := 3
# [attente, durée du rétrécissement, rayon final, dégâts par seconde]
const ROYALE_ZONE := [[55.0, 35.0, 92.0, 2.0], [35.0, 28.0, 58.0, 4.0], [28.0, 24.0, 32.0, 7.0], [22.0, 20.0, 13.0, 10.0], [15.0, 20.0, 0.0, 15.0]]
const TEAM_ZONE := [[40.0, 35.0, 12.0, 5.0], [15.0, 15.0, 0.0, 10.0]]
const NAMES := ["Orion", "Zéphyr", "Blaze", "Kira", "Luna", "Titan", "Écho", "Raven", "Pixel", "Atlas", "Comète", "Shadow", "Neko", "Drako", "Sasha", "Milo", "Yuna", "Rex", "Iris", "Django", "Nox", "Tara", "Loki", "Zola", "Enzo", "Maya"]

var mode := {}
var royale := true
var island: Island
var player: Player
var hud: Hud
var fighters: Array[Node3D] = []
var loots: Array[Dictionary] = []
var chests: Array[Dictionary] = []
var finished := false
var elapsed := 0.0
var pause := 0.0
var score := [0, 0]
var round_index := 0

var zone_center := Vector2.ZERO
var zone_radius := 150.0
var next_center := Vector2.ZERO
var next_radius := 92.0
var zone_wait := 55.0
var shrinking := false
var phase := 0

var _phases := ROYALE_ZONE
var _from_center := Vector2.ZERO
var _from_radius := 150.0
var _zone_mesh := MeshInstance3D.new()
var _zone_tick := 0.0
var _round_over := false
var _ui_audio := AudioStreamPlayer.new()
var _chest_meshes: Array = []
var _tick := 0
var _place := ""
var _burst_mesh := SphereMesh.new()


func _ready() -> void:
    randomize()
    Save.load_data()
    mode = Save.mode()
    royale = mode["id"] == "royale"
    var high := Save.high()
    get_viewport().scaling_3d_scale = 1.0 if high else 0.75
    get_viewport().mesh_lod_threshold = 1.0 if high else 3.0
    SkyMaker.setup(self, high)
    SkyMaker.clouds(self, 190.0, 430.0, -80.0, 45.0)
    _ui_audio.max_polyphony = 5
    add_child(_ui_audio)
    _burst_mesh.radius = 0.06
    _burst_mesh.height = 0.12
    _burst_mesh.radial_segments = 6
    _burst_mesh.rings = 3
    island = Island.new()
    add_child(island)
    island.build(not high)
    _make_zone()
    _make_chest_meshes()
    _spawn_fighters()
    var layer := CanvasLayer.new()
    add_child(layer)
    hud = Hud.new()
    hud.game = self
    player.hud = hud
    layer.add_child(hud)
    if royale:
        _start_royale()
    else:
        _start_round()


func camera_position() -> Vector3:
    return player.camera.global_position


# ---------- Mise en place ----------

func _spawn_fighters() -> void:
    var names := NAMES.duplicate()
    names.shuffle()
    var skins := Skins.LIST.keys()
    var gliders := Gliders.LIST.keys()
    var size: int = mode["team"]
    var total := ROYALE_SIZE if royale else size * 2
    for i in total:
        var side := i if royale else (0 if i < size else 1)
        if i == 0:
            player = Player.new()
            player.setup(self, "Toi", Save.data["skin"], Save.data["glider"], side)
            _register(player)
        else:
            var bot := Bot.new()
            bot.setup(self, names[i % names.size()], skins[(i * 3 + randi() % 3) % skins.size()], gliders[randi() % gliders.size()], side)
            _register(bot)


func _register(fighter: Node3D) -> void:
    fighter.died.connect(_on_died)
    fighters.append(fighter)
    add_child(fighter)


func _start_royale() -> void:
    for xf in island.chests:
        _add_chest(xf)
    for spot in island.loot_spots:
        _add_loot(spot, _random_item())
    var start := randf() * TAU
    for i in fighters.size():
        var a := start + float(i) / fighters.size() * TAU
        var fighter := fighters[i]
        fighter.global_position = Vector3(cos(a) * 92.0, 185.0 + randf() * 14.0, sin(a) * 92.0)
        fighter.rotation.y = atan2(cos(a), sin(a))
        fighter.state = "chute"
        if fighter == player:
            player.yaw = fighter.rotation.y
            player.pitch = -0.55
        else:
            var place: Array = island.PLACES.values().pick_random()
            var spot: Vector2 = place[0] + Vector2.from_angle(randf() * TAU) * randf() * place[1] * 0.8
            fighter.land_at(Vector3(spot.x, 0, spot.y))
    hud.toast("SAUT : ouvrir le planeur" if hud.touch else "ESPACE : ouvrir le planeur")
    _plan_zone()


func _start_round() -> void:
    round_index += 1
    _round_over = false
    _phases = TEAM_ZONE
    for loot in loots:
        loot["node"].queue_free()
    loots.clear()
    var place: Array = island.PLACES.values().pick_random()
    zone_center = place[0]
    zone_radius = 46.0
    phase = 0
    var axis := Vector2.from_angle(randf() * TAU)
    for i in fighters.size():
        var fighter := fighters[i]
        fighter.reset()
        fighter.shield = 50.0
        fighter.slots = [Items.weapon("assaut", 1), Items.weapon("pompe", 1), Items.weapon("sniper", 1), Items.heal("mini", 3), Items.heal("kit", 1)] as Array[Dictionary]
        fighter.slot = -1
        fighter.select(0)
        var side := 1.0 if fighter.team == 0 else -1.0
        var rank := i % int(mode["team"])
        var spot := _free_spot(zone_center + axis * side * 27.0 + axis.orthogonal() * (rank - (int(mode["team"]) - 1) / 2.0) * 3.0)
        fighter.global_position = spot
        fighter.frozen = true
        fighter.rotation.y = atan2(axis.x * side, axis.y * side)
        if fighter == player:
            player.yaw = fighter.rotation.y
            player.pitch = -0.12
            player.focus = player
        else:
            fighter.goal = Vector3(zone_center.x, 0, zone_center.y)
    _plan_zone()
    pause = 3.6
    hud.banner("MANCHE %d" % round_index, "Équipe bleue %d  –  %d Équipe rouge" % [score[0], score[1]])


# Point dégagé au sol le plus proche de l'endroit voulu.
func _free_spot(p: Vector2) -> Vector3:
    var space := get_world_3d().direct_space_state
    for i in 40:
        var q := (p + Vector2.from_angle(i * 2.4) * sqrt(i) * 1.6).limit_length(120.0)
        var y := island.ground(q.x, q.y)
        var query := PhysicsRayQueryParameters3D.create(Vector3(q.x, y + 70.0, q.y), Vector3(q.x, y - 3.0, q.y), 1)
        var hit := space.intersect_ray(query)
        if not hit.is_empty() and hit["position"].y < y + 1.2:
            return hit["position"] + Vector3(0, 0.15, 0)
    return Vector3(p.x, island.ground(p.x, p.y) + 1.0, p.y)


# ---------- Butin ----------

func _rarity() -> int:
    var roll := randf()
    return 3 if roll < 0.06 else (2 if roll < 0.22 else (1 if roll < 0.55 else 0))


func _random_item() -> Dictionary:
    var roll := randf()
    if roll < 0.62:
        return Items.weapon(["assaut", "assaut", "pompe", "pompe", "sniper"].pick_random(), _rarity())
    if roll < 0.8:
        return Items.heal("mini", 2)
    return Items.heal("gros" if roll < 0.9 else "kit")


func _add_loot(pos: Vector3, item: Dictionary) -> void:
    var node := Node3D.new()
    node.position = pos
    add_child(node)
    var spin := Node3D.new()
    spin.position.y = 0.75
    spin.rotation = Vector3(0, randf() * TAU, 0.18 if item["type"] == "arme" else 0.0)
    spin.scale = Vector3.ONE * (1.35 if item["type"] == "arme" else 1.5)
    node.add_child(spin)
    for mesh: ArrayMesh in Items.mesh_of(item):
        var part := MeshInstance3D.new()
        part.mesh = mesh
        part.visibility_range_end = 60.0
        part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        spin.add_child(part)
    var halo := MeshInstance3D.new()
    halo.mesh = _halo(item["rarity"])
    halo.position.y = 0.05
    halo.visibility_range_end = 60.0
    halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.add_child(halo)
    loots.append({"node": node, "spin": spin, "pos": pos, "item": item})


var _halos := {}
func _halo(rarity: int) -> Mesh:
    if not _halos.has(rarity):
        var kit := Kit.new()
        var color: Color = Items.RARITY[rarity]["color"]
        kit.lathe(Vector3.ZERO, Vector3.UP, [[0, 0.5], [0.03, 0.48], [0.03, 0.38], [0.0, 0.36]], color, 22, Kit.GLOW)
        _halos[rarity] = kit.commit()
    return _halos[rarity]


func _make_chest_meshes() -> void:
    var gold := Color(1.0, 0.76, 0.2)
    var blue := Color(0.13, 0.3, 0.62)
    var base := Kit.new()
    base.box(Vector3(0, 0.27, 0), Vector3(1.1, 0.5, 0.7), blue, 0.06)
    for x: float in [-0.42, 0.42]:
        base.box(Vector3(x, 0.27, 0), Vector3(0.13, 0.54, 0.75), gold, 0.03, Kit.METAL)
    base.box(Vector3(0, 0.06, 0), Vector3(1.16, 0.12, 0.76), gold, 0.03, Kit.METAL)
    base.box(Vector3(0, 0.5, 0), Vector3(0.98, 0.04, 0.58), Color(0.6, 0.95, 1.0), 0.0, Kit.GLOW)
    var lid := Kit.new()
    var rings := []
    for x: float in [-0.55, -0.5, 0.5, 0.55]:
        rings.append([Vector3(x, 0.05, 0.35), 0.24 if absf(x) < 0.52 else 0.2, 0.36 if absf(x) < 0.52 else 0.32, blue, null, 2.8])
    lid.loft(rings, 16, Vector3.UP, Vector3.BACK)
    for x: float in [-0.42, 0.42]:
        lid.loft([[Vector3(x - 0.065, 0.05, 0.35), 0.265, 0.385, gold, null, 2.8], [Vector3(x + 0.065, 0.05, 0.35), 0.265, 0.385, gold, null, 2.8]], 16, Vector3.UP, Vector3.BACK, Kit.METAL)
    lid.box(Vector3(0, 0.04, 0.72), Vector3(0.24, 0.24, 0.08), gold, 0.03, Kit.METAL)
    lid.box(Vector3(0, 0.04, 0.765), Vector3(0.1, 0.1, 0.02), Color(0.5, 0.95, 1.0), 0.0, Kit.GLOW)
    _chest_meshes = [base.commit(), lid.commit()]


func _add_chest(xf: Transform3D) -> void:
    var node := Node3D.new()
    node.transform = xf
    add_child(node)
    var base := MeshInstance3D.new()
    base.mesh = _chest_meshes[0]
    base.visibility_range_end = 90.0
    node.add_child(base)
    var lid := MeshInstance3D.new()
    lid.mesh = _chest_meshes[1]
    lid.position = Vector3(0, 0.5, -0.35)
    lid.visibility_range_end = 90.0
    node.add_child(lid)
    chests.append({"node": node, "lid": lid, "pos": xf.origin, "open": false})


func open_chest(chest: Dictionary, fighter: Node3D) -> void:
    if chest["open"]:
        return
    chest["open"] = true
    var lid: MeshInstance3D = chest["lid"]
    create_tween().tween_property(lid, "rotation:x", -1.9, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    fighter.play("coffre")
    var node: Node3D = chest["node"]
    show_burst(node.global_position + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.35), 14, 4.0)
    var items := [Items.weapon(["assaut", "pompe", "sniper"].pick_random(), mini(3, _rarity() + int(randf() < 0.35))), Items.heal(["mini", "gros", "kit"].pick_random()), _random_item()]
    for i in 3:
        var out := node.global_basis * Vector3((i - 1) * 1.05, 0, 1.35 - absf(i - 1) * 0.2)
        # Reste devant un mur au lieu de le traverser
        var from := node.global_position + Vector3(0, 0.6, 0)
        var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + out * 1.2, 1))
        if not hit.is_empty():
            out *= 0.45
        _add_loot(node.global_position + out, items[i])


func useful(fighter: Node3D, item: Dictionary) -> bool:
    var same: int = fighter.find(item["id"])
    if same >= 0:
        if item["type"] == "arme":
            return fighter.slots[same]["rarity"] < item["rarity"]
        return fighter.slots[same]["count"] < Items.HEALS[item["id"]]["stack"]
    return fighter.slots.has({})


func nearest_loot(fighter: Node3D, reach: float) -> Vector3:
    var best := reach
    var found := Vector3.INF
    var here := fighter.global_position
    for loot in loots:
        var pos: Vector3 = loot["pos"]
        var gap := pos.distance_to(here)
        if gap < best and absf(pos.y - here.y) < 2.5 and useful(fighter, loot["item"]) and not is_outside(pos):
            best = gap
            found = pos
    for chest in chests:
        var pos: Vector3 = chest["pos"]
        var gap := pos.distance_to(here)
        if not chest["open"] and gap < best and absf(pos.y - here.y) < 2.5 and not is_outside(pos):
            best = gap
            found = pos
    return found


# Ramasse ce qui est à portée ; les bots ouvrent aussi les coffres.
func pick_up(fighter: Node3D) -> void:
    var here := fighter.global_position
    for i in range(loots.size() - 1, -1, -1):
        var loot := loots[i]
        if here.distance_squared_to(loot["pos"]) < 3.2 and fighter.collect(loot["item"]):
            fighter.play("butin")
            if fighter == player:
                hud.gained(loot["item"])
            loot["node"].queue_free()
            loots.remove_at(i)
    if fighter != player:
        for chest in chests:
            if not chest["open"] and here.distance_squared_to(chest["pos"]) < 5.0:
                open_chest(chest, fighter)


# Ce que le bouton d'action ferait maintenant.
func action_for(fighter: Node3D) -> Dictionary:
    var here := fighter.global_position
    for chest in chests:
        if not chest["open"] and here.distance_squared_to(chest["pos"]) < 6.0:
            return {"text": "OUVRIR LE COFFRE", "chest": chest}
    for i in loots.size():
        if here.distance_squared_to(loots[i]["pos"]) < 3.6:
            return {"text": "PRENDRE : " + Items.item_name(loots[i]["item"]), "loot": i, "color": Items.RARITY[loots[i]["item"]["rarity"]]["color"]}
    return {}


func interact(fighter: Node3D) -> void:
    var action := action_for(fighter)
    if action.has("chest"):
        open_chest(action["chest"], fighter)
        var text := Save.progress("coffres")
        if text != "":
            hud.toast(text)
    elif action.has("loot"):
        var loot: Dictionary = loots[action["loot"]]
        loots.remove_at(action["loot"])
        loot["node"].queue_free()
        if not fighter.collect(loot["item"]):
            _add_loot(fighter.global_position + fighter.global_basis * Vector3(0, 0, -1.2), fighter.swap(loot["item"]))
        fighter.play("butin")
        hud.gained(loot["item"])


# ---------- Zone ----------

func random_point(radius: float) -> Vector3:
    var p := (next_center + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * radius).limit_length(116.0)
    return Vector3(p.x, island.ground(p.x, p.y), p.y)


# Les équipiers suivent un ennemi connu ou le centre de la zone.
func team_goal(fighter: Node3D) -> Vector3:
    if royale:
        return random_point(next_radius * 0.8)
    for other in fighters:
        if other.alive and other.team != fighter.team and randf() < 0.5:
            return other.global_position
    return random_point(next_radius)


func is_outside(pos: Vector3) -> bool:
    return Vector2(pos.x, pos.z).distance_to(zone_center) > zone_radius


func alive_count(side := -1) -> int:
    var count := 0
    for fighter in fighters:
        if fighter.alive and (side < 0 or fighter.team == side):
            count += 1
    return count


func _plan_zone() -> void:
    var plan: Array = _phases[phase]
    zone_wait = plan[0]
    next_radius = plan[2]
    shrinking = false
    _from_center = zone_center
    _from_radius = zone_radius
    var room := maxf(0.0, minf(zone_radius, 132.0) - next_radius)
    next_center = zone_center + Vector2.from_angle(randf() * TAU) * randf() * room * (0.75 if royale else 0.3)
    next_center = next_center.limit_length(maxf(20.0, 108.0 - next_radius * 0.6))


func _update_zone(delta: float) -> void:
    zone_wait -= delta
    if shrinking:
        var t := clampf(1.0 - zone_wait / float(_phases[phase][1]), 0.0, 1.0)
        zone_center = _from_center.lerp(next_center, t)
        zone_radius = lerpf(_from_radius, next_radius, t)
        if zone_wait <= 0.0:
            if phase < _phases.size() - 1:
                phase += 1
                _plan_zone()
            else:
                zone_wait = 0.0
    elif zone_wait <= 0.0:
        shrinking = true
        zone_wait = _phases[phase][1]
        hud.toast("La zone rétrécit !")
        play_ui("zone")
    _zone_mesh.position = Vector3(zone_center.x, 60, zone_center.y)
    _zone_mesh.scale = Vector3(maxf(zone_radius, 0.05), 1, maxf(zone_radius, 0.05))
    _zone_tick += delta
    if _zone_tick >= 1.0:
        _zone_tick -= 1.0
        for fighter in fighters.duplicate():
            if fighter.alive and fighter.state != "chute" and is_outside(fighter.global_position):
                fighter.take_damage(_phases[phase][3], null)


func _make_zone() -> void:
    var shader := Shader.new()
    shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
void fragment() {
    vec2 p = UV * vec2(90.0, 26.0);
    float line = smoothstep(0.9, 1.0, abs(sin(p.y * 1.6 + TIME * 0.7))) + smoothstep(0.93, 1.0, abs(sin(p.x * 1.6 + sin(p.y + TIME) * 0.6)));
    ALBEDO = mix(vec3(0.42, 0.16, 1.0), vec3(0.5, 0.75, 1.0), clamp(line, 0.0, 1.0));
    // Discret de loin, bien visible quand on s'en approche
    float near = 1.0 - smoothstep(15.0, 75.0, length(VERTEX));
    ALPHA = mix(0.1 + line * 0.03, 0.24 + clamp(line, 0.0, 1.0) * 0.35, near) * smoothstep(0.02, 0.3, UV.y);
}
"""
    var mat := ShaderMaterial.new()
    mat.shader = shader
    var mesh := CylinderMesh.new()
    mesh.top_radius = 1.0
    mesh.bottom_radius = 1.0
    mesh.height = 260.0
    mesh.radial_segments = 72
    mesh.rings = 1
    mesh.cap_top = false
    mesh.cap_bottom = false
    mesh.material = mat
    _zone_mesh.mesh = mesh
    _zone_mesh.scale = Vector3(150, 1, 150)
    _zone_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(_zone_mesh)


# ---------- Déroulement ----------

func _physics_process(delta: float) -> void:
    elapsed += delta
    _tick += 1
    player.update_camera(delta)
    if pause > 0.0:
        _countdown(delta)
        return
    if finished:
        return
    if player.alive and _tick % 6 == 0:
        pick_up(player)
        var here := island.place_name(player.global_position)
        if royale and player.state == "sol" and here != _place and here != "":
            hud.place(here)
        _place = here
    if not _round_over:
        _update_zone(delta)


func _countdown(delta: float) -> void:
    var before := ceili(pause)
    pause = maxf(0.0, pause - delta)
    if _round_over:
        if pause <= 0.0:
            _start_round()
        return
    if ceili(pause) != before and pause > 0.0 and pause < 3.0:
        hud.banner(str(ceili(pause)), "")
        play_ui("clic")
    if pause <= 0.0:
        hud.banner("COMBAT !", "")
        play_ui("zone")
        for fighter in fighters:
            fighter.frozen = false


func _process(delta: float) -> void:
    var here := camera_position()
    for loot in loots:
        if here.distance_squared_to(loot["pos"]) < 2500.0:
            loot["spin"].rotation.y += delta * 1.6


func _on_died(fighter: Node3D, killer: Node3D) -> void:
    if royale and fighter.global_position.y > -20.0:
        var k := 0
        for item: Dictionary in fighter.slots:
            if not item.is_empty() and item["id"] != "pistolet":
                var spot := fighter.global_position + Vector3(cos(k * 1.6), 0, sin(k * 1.6)) * (0.9 if k > 0 else 0.0)
                _add_loot(spot, item)
                k += 1
    hud.feed(killer, fighter)
    if killer == player:
        hud.eliminated(fighter.display_name)
        play_ui("elimination")
        var text := Save.progress("elims")
        if text != "":
            hud.toast(text)
    if player.focus == fighter:
        # Vue spectateur : un équipier, sinon celui qui t'a éliminé
        player.focus = killer if killer else fighter
        for other in fighters:
            if not royale and other.alive and other.team == player.team:
                player.focus = other
    if royale:
        _check_royale(fighter)
    else:
        _check_round()


func _check_royale(fighter: Node3D) -> void:
    var left := alive_count()
    if fighter == player:
        _finish(false, left + 1)
    elif left <= 1 and player.alive:
        _finish(true, 1)
    if left <= 1:
        finished = true


func _check_round() -> void:
    if _round_over:
        return
    var blue := alive_count(0)
    var red := alive_count(1)
    if blue > 0 and red > 0:
        return
    _round_over = true
    var won := blue > 0
    score[0 if won else 1] += 1
    if score.max() >= ROUNDS:
        finished = true
        for f in fighters:
            f.frozen = false
        _finish(score[0] > score[1], 1 if score[0] > score[1] else 2)
        return
    hud.banner("MANCHE GAGNÉE !" if won else "MANCHE PERDUE", "%d  –  %d" % score)
    play_ui("victoire" if won else "defaite")
    pause = 3.2


func _finish(won: bool, place: int) -> void:
    if won:
        finished = true
    play_ui("victoire" if won else "defaite")
    var coins: int = 20 + player.kills * 15 + (120 if won else maxi(0, 11 - place) * 4)
    var xp: int = 60 + player.kills * 40 + (250 if won else maxi(0, 20 - place) * 6)
    var data := Save.data
    data["games"] = int(data["games"]) + 1
    data["wins"] = int(data["wins"]) + int(won)
    data["elims"] = int(data["elims"]) + player.kills
    data["best"] = maxi(int(data["best"]), player.kills)
    data["coins"] = int(data["coins"]) + coins
    data["xp"] = int(data["xp"]) + xp
    if won:
        Save.progress("victoires")
    Save.store()
    hud.show_end(won, place, coins, xp)


# ---------- Effets ----------

func play_ui(id: String) -> void:
    _ui_audio.stream = Sounds.stream(id)
    _ui_audio.play()


func glass(color: Color, alpha: float) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat.albedo_color = Color(color, alpha)
    return mat


func _effect(mesh: Mesh, life: float) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)
    get_tree().create_timer(life).timeout.connect(node.queue_free)
    return node


func show_tracer(from: Vector3, to: Vector3, color: Color) -> void:
    var length := from.distance_to(to)
    if length < 1.0 or from.distance_to(camera_position()) > 150.0:
        return
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.035, 0.035, length)
    mesh.material = glass(color.lerp(Color.WHITE, 0.45), 0.8)
    var node := _effect(mesh, 0.07)
    var up := Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT
    node.look_at_from_position((from + to) / 2.0, to, up)


func show_flash(at: Vector3, size: float) -> void:
    if at.distance_to(camera_position()) > 90.0:
        return
    var kit := Kit.new()
    for k in 5:
        var a := k * TAU / 5.0 + randf()
        kit.tube([Vector3.ZERO, Vector3(cos(a), sin(a), 0) * 0.09, Vector3(cos(a), sin(a), 0) * randf_range(0.16, 0.26)], [0.03, 0.025, 0.001], Color(1.0, 0.8, 0.35), 4, Kit.GLOW)
    kit.ball(Vector3.ZERO, Vector3.ONE * 0.07, Color(1, 1, 0.85), 6, 4, Kit.GLOW)
    var node := _effect(kit.commit(), 0.05)
    node.position = at
    node.scale = Vector3.ONE * size
    if not at.is_equal_approx(camera_position()):
        node.look_at(camera_position())


# Éclats projetés : impacts, coffres, soins, éliminations.
func show_burst(at: Vector3, color: Color, amount: int, speed: float) -> void:
    if at.distance_to(camera_position()) > 80.0:
        return
    var node := CPUParticles3D.new()
    node.mesh = _burst_mesh
    node.material_override = glass(color, 1.0)
    node.one_shot = true
    node.explosiveness = 1.0
    node.amount = amount
    node.lifetime = 0.5
    node.direction = Vector3.UP
    node.spread = 180.0
    node.initial_velocity_min = speed * 0.5
    node.initial_velocity_max = speed
    node.gravity = Vector3(0, -7, 0)
    node.scale_amount_min = 0.6
    node.scale_amount_max = 1.6
    node.position = at
    add_child(node)
    node.emitting = true
    get_tree().create_timer(0.7).timeout.connect(node.queue_free)


func show_wave(pos: Vector3, radius: float) -> void:
    var mesh := SphereMesh.new()
    mesh.radius = 1.0
    mesh.height = 2.0
    mesh.radial_segments = 28
    mesh.rings = 14
    var mat := glass(Color(0.3, 0.88, 1.0), 0.5)
    mesh.material = mat
    var node := _effect(mesh, 0.5)
    node.position = pos + Vector3(0, 0.6, 0)
    node.scale = Vector3.ONE * 0.3
    var tween := create_tween().set_parallel()
    tween.tween_property(node, "scale", Vector3.ONE * radius, 0.35).set_ease(Tween.EASE_OUT)
    tween.tween_property(mat, "albedo_color:a", 0.0, 0.42)
