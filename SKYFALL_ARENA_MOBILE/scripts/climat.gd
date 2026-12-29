extends Node3D
# Le climat change avec le milieu : ciel, brouillard, lumière, particules, ambiance sonore et foudre.

const Kit := preload("res://scripts/kit.gd")
const Biomes := preload("res://scripts/biomes.gd")
const Sounds := preload("res://scripts/sounds.gd")

const PULSE := 3.2            # secondes entre deux éclairs

var game: Node3D
var here := "prairie"

var _env: Environment
var _sky: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _dome: MeshInstance3D
var _now := {}
var _air := {}
var _voices: Array[AudioStreamPlayer] = []
var _voice := 0
var _heard := ""
var _look := 0.0
var _paint := 0.0
var _flash := 0.0
var _pulse := -1
var _charge := MeshInstance3D.new()
var _bolts: Array[ArrayMesh] = []


func setup(owner_game: Node3D, parts: Dictionary) -> void:
    game = owner_game
    _env = parts["env"]
    _sky = parts["ciel"]
    _sun = parts["soleil"]
    _sky.sky_cover = _stars()
    if parts.has("dome"):
        _dome = parts["dome"]
        _dome.material_override.set_shader_parameter("cover", _sky.sky_cover)
    _now = _target("prairie", 1.0)
    for k in 2:
        var voice := AudioStreamPlayer.new()
        voice.volume_db = -60.0
        add_child(voice)
        _voices.append(voice)
    var orb := SphereMesh.new()
    orb.radius = 1.0
    orb.height = 2.0
    orb.radial_segments = 14
    orb.rings = 7
    _charge.mesh = orb
    _charge.material_override = game.glass(Color(0.6, 0.85, 1.0), 0.5)
    _charge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _charge.visible = false
    add_child(_charge)
    _apply()


func _stars() -> ImageTexture:
    var image := Image.create(1024, 512, false, Image.FORMAT_RGBA8)
    var rng := RandomNumberGenerator.new()
    rng.seed = 3
    for k in 1500:
        var v := rng.randf_range(4.0, 250.0)
        # Une traînée plus dense dessine la voie lactée
        var u := rng.randf() * 1023.0
        if k % 3 == 0:
            v = clampf(120.0 + sin(u * TAU / 1024.0) * 70.0 + rng.randfn() * 16.0, 4.0, 250.0)
        var c := Color(0.75, 0.85, 1.0).lerp(Color(1.0, 0.86, 0.7), rng.randf())
        c.a = pow(rng.randf(), 2.5) * 0.9 + 0.1
        image.set_pixel(int(u), int(v), c)
        if c.a > 0.75:
            c.a *= 0.45
            image.set_pixel(mini(1023, int(u) + 1), int(v), c)
            image.set_pixel(int(u), int(v) + 1, c)
    return ImageTexture.create_from_image(image)


# near : 1 au sol, 0 en altitude, où l'on garde un ciel dégagé.
func _target(id: String, near: float) -> Dictionary:
    var a: Dictionary = Biomes.LIST["prairie"]
    var b: Dictionary = Biomes.LIST[id]
    var out := {}
    for key: String in ["haut", "bas", "brume", "ambiance", "soleil"]:
        out[key] = (a[key] as Color).lerp(b[key], near)
    for key: String in ["dense", "clair", "force", "etoiles"]:
        out[key] = lerpf(a[key], b[key], near)
    return out


func _apply() -> void:
    _sky.sky_top_color = _now["haut"]
    _sky.sky_horizon_color = _now["bas"]
    _sky.ground_horizon_color = _now["bas"]
    _sky.ground_bottom_color = (_now["haut"] as Color).lerp(_now["bas"], 0.45)
    _sky.sky_cover_modulate = Color(1, 1, 1, _now["etoiles"])
    _env.fog_light_color = _now["brume"]
    _env.fog_density = _now["dense"]
    _env.ambient_light_color = _now["ambiance"]
    _env.ambient_light_energy = _now["clair"]
    _sun.light_color = _now["soleil"]
    if _dome:
        var paint: ShaderMaterial = _dome.material_override
        paint.set_shader_parameter("top", _sky.sky_top_color)
        paint.set_shader_parameter("low", _sky.sky_horizon_color)
        paint.set_shader_parameter("deep", _sky.ground_bottom_color)
        paint.set_shader_parameter("stars", _now["etoiles"])
        paint.set_shader_parameter("sun_color", _now["soleil"])


func update(delta: float) -> void:
    var eye: Vector3 = game.camera_position()
    if _dome:
        _dome.global_position = eye
    var above: float = eye.y - 6.0
    _look -= delta
    if _look <= 0.0:
        _look = 0.25
        here = game.island.biome_at(eye)
        if above > 60.0:
            here = "prairie"
        _listen()
    var goal := _target(here, 1.0 - smoothstep(24.0, 60.0, above))
    var rate := 1.0 - exp(-delta * 1.5)
    var moving := false
    for key: String in goal:
        var gap := absf(goal[key] - _now[key]) if goal[key] is float else (Vector3(goal[key].r, goal[key].g, goal[key].b) - Vector3(_now[key].r, _now[key].g, _now[key].b)).length()
        moving = moving or gap > (0.00005 if key == "dense" else 0.004)
        _now[key] = lerp(_now[key], goal[key], rate)
    _paint -= delta
    if moving and _paint <= 0.0:
        # Le ciel n'est repeint que dix fois par seconde, et seulement pendant un changement
        _paint = 0.1
        _apply()
    _flash = maxf(0.0, _flash - delta * 3.2)
    _sun.light_energy = _now["force"] + _flash * 1.8
    _breathe(eye, above)
    for k in 2:
        var goal_db := -11.0 if k == _voice and _heard != "" and above < 45.0 else -60.0
        _voices[k].volume_db = move_toward(_voices[k].volume_db, goal_db, delta * (42.0 if goal_db > -50.0 else 24.0))
        if _voices[k].volume_db < -58.0 and _voices[k].playing and k != _voice:
            _voices[k].stop()
    _thunder(eye)


func _listen() -> void:
    if here == _heard:
        return
    _heard = here
    _voice = 1 - _voice
    _voices[_voice].stream = Sounds.ambience({"ruines": "sable", "nuit": "vide"}.get(here, here))
    _voices[_voice].pitch_scale = {"ruines": 0.8, "nuit": 0.72}.get(here, 1.0)
    _voices[_voice].play()


# ---------- Particules ----------

func _breathe(eye: Vector3, above: float) -> void:
    var kind: String = Biomes.LIST[here]["air"] if above < 45.0 else ""
    for key: String in _air:
        _air[key].emitting = key == kind
    if kind == "":
        return
    if not _air.has(kind):
        _air[kind] = _make_air(kind)
    var drops: CPUParticles3D = _air[kind]
    var row: Array = Biomes.AIR[kind]
    var way: Vector3 = row[3]
    if kind == "sable":
        way += game.island.gust(eye, game.elapsed) * 1.6
        drops.direction = way.normalized()
        drops.initial_velocity_min = way.length() * 0.8
        drops.initial_velocity_max = way.length() * 1.2
    drops.global_position = eye - way * float(row[5]) * 0.45 - game.player.camera.global_basis.z * 7.0


# Prépare toutes les particules d'avance, sans les montrer.
func warm() -> void:
    for id: String in Biomes.LIST:
        var kind: String = Biomes.LIST[id]["air"]
        if kind != "" and not _air.has(kind):
            _air[kind] = _make_air(kind)
            _air[kind].emitting = false


func _make_air(kind: String) -> CPUParticles3D:
    var row: Array = Biomes.AIR[kind]
    var drops := CPUParticles3D.new()
    drops.amount = row[0]
    drops.lifetime = row[5]
    drops.preprocess = row[5]
    drops.local_coords = false
    drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    drops.emission_box_extents = Vector3(16, 8, 16) if kind != "pluie" else Vector3(14, 5, 14)
    var way: Vector3 = row[3]
    drops.direction = way.normalized()
    drops.spread = 4.0 if row[6] > 1.0 else 32.0
    drops.initial_velocity_min = way.length() * 0.7
    drops.initial_velocity_max = way.length() * 1.3
    drops.gravity = Vector3.ZERO
    drops.scale_amount_min = 0.6
    drops.scale_amount_max = 1.5
    if row[6] <= 1.0:
        var curve := Curve.new()
        for q: Vector2 in [Vector2(0, 0), Vector2(0.15, 1), Vector2(0.8, 1), Vector2(1, 0)]:
            curve.add_point(q)
        drops.scale_amount_curve = curve
    var leaf := kind in ["petales", "feuilles", "automne"]
    var sheet := QuadMesh.new()
    sheet.size = Vector2(row[1] * (1.7 if leaf else 2.0), row[1] * 2.0 * row[6])
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = row[2]
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    if leaf:
        # Feuilles et pétales virevoltent
        drops.particle_flag_rotate_y = true
        drops.angular_velocity_min = -220.0
        drops.angular_velocity_max = 220.0
        drops.angle_max = 360.0
        mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
    else:
        mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        var dot := GradientTexture2D.new()
        dot.width = 32
        dot.height = 32
        dot.fill = GradientTexture2D.FILL_RADIAL
        dot.fill_from = Vector2(0.5, 0.5)
        dot.fill_to = Vector2(0.5, 0.0)
        var ramp := Gradient.new()
        ramp.set_color(0, Color(1, 1, 1, 0.55 if kind == "pluie" else 1.0))
        ramp.set_color(1, Color(1, 1, 1, 0))
        dot.gradient = ramp
        mat.albedo_texture = dot
        if kind == "pluie":
            mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
            mat.billboard_keep_scale = true
        elif row[6] > 1.0:
            drops.particle_flag_align_y = true
        else:
            mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
            mat.billboard_keep_scale = true
    sheet.material = mat
    drops.mesh = sheet
    drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    drops.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
    add_child(drops)
    return drops


# ---------- Foudre ----------

# Le tour des pylônes dépend du temps de la partie : tout le monde voit le même éclair.
func _thunder(eye: Vector3) -> void:
    var rods: Array[Vector3] = game.island.rods
    if rods.is_empty():
        return
    var turn := int(game.elapsed / PULSE)
    var spot := rods[(turn * 5 + turn / 3) % rods.size()]
    var into := fmod(game.elapsed, PULSE)
    var close := eye.distance_to(spot) < 190.0
    _charge.visible = close and into < 1.5
    if _charge.visible:
        _charge.global_position = spot
        _charge.scale = Vector3.ONE * (0.4 + into * 1.1 + 0.15 * sin(into * 40.0))
    if into < 1.5 or turn == _pulse:
        return
    _pulse = turn
    if close:
        _strike(spot, eye)
    for fighter: Node3D in game.fighters:
        if not fighter.simulated or not fighter.alive or fighter.state in ["baleine", "chute"]:
            continue
        var gap := Vector2(fighter.global_position.x - spot.x, fighter.global_position.z - spot.z).length()
        if gap < 3.7 and fighter.global_position.y < spot.y + 2.0:
            # La foudre blesse, mais recharge toute l'énergie
            fighter.energy = 100.0
            fighter.take_damage(20.0, null)


func _strike(spot: Vector3, eye: Vector3) -> void:
    if _bolts.is_empty():
        var rng := RandomNumberGenerator.new()
        for v in 3:
            var kit := Kit.new()
            var path := [Vector3.ZERO]
            var radii := [0.34]
            for k in range(1, 15):
                path.append(Vector3(rng.randf_range(-1, 1) * (1.2 + k * 0.22), k * 5.0, rng.randf_range(-1, 1) * (1.2 + k * 0.22)))
                radii.append(0.3 - k * 0.012)
                if k % 4 == 2:
                    var from: Vector3 = path[k]
                    var side := Vector3(rng.randf_range(-1, 1), -0.35, rng.randf_range(-1, 1)).normalized()
                    kit.tube([from, from + side * 3.5 + Vector3(0.6, 0.4, 0), from + side * 8.0], [0.16, 0.11, 0.01], Color(0.8, 0.92, 1.0), 4, Kit.GLOW)
            kit.tube(path, radii, Color(0.92, 0.97, 1.0), 5, Kit.GLOW)
            _bolts.append(kit.commit())
    var node := MeshInstance3D.new()
    node.mesh = _bolts[_pulse % 3]
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)
    node.global_position = spot
    node.rotation.y = _pulse * 1.7
    _flash = 1.0 if here == "orage" else 0.35
    var tween := node.create_tween()
    tween.tween_interval(0.07)
    tween.tween_callback(func() -> void: node.visible = false)
    tween.tween_interval(0.05)
    tween.tween_callback(func() -> void: node.visible = true)
    tween.tween_property(node, "scale", Vector3(0.05, 1, 0.05), 0.16)
    tween.tween_callback(node.queue_free)
    game.show_burst(spot, Color(0.75, 0.9, 1.0), 14, 7.0)
    if eye.distance_to(spot) < 120.0:
        game.sound_at("eclair", spot)
