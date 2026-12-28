extends Node3D
# L'île : quatorze régions, bâtiments visitables, îlots volants et décors.

const Kit := preload("res://scripts/kit.gd")
const Regions := preload("res://scripts/regions.gd")

const RADIUS := 230.0
# Côté, en mètres, couvert par l'image de la mini-carte
const MAP_SIZE := 510.0
const WATER := -0.9
const LAVA := 13.0
const CENTER := Vector2(0, 0)
const CITY := Vector2(95, -70)
const FOREST := Vector2(-95, -75)
const PEAK := Vector2(0, -170)
const DESERT := Vector2(150, 45)
const LAKE := Vector2(60, 160)
const VILLAGE := Vector2(-45, 120)
const RUINS := Vector2(-150, 30)
const ARENA := Vector2(75, 68)
const PARK := Vector2(108, -152)
const HARBOR := Vector2(196, -40)
const STATION := Vector2(-74, 42)
const SWAMP := Vector2(-138, 112)
const VOLCANO := Vector2(-108, -152)
const PLACES := {
    "Tour Zénith": [CENTER, 19.0], "Néo-Cité": [CITY, 34.0], "Bois Brumeux": [FOREST, 36.0], "Pic Givré": [PEAK, 32.0],
    "Désert Rouge": [DESERT, 34.0], "Lac Miroir": [LAKE, 24.0], "Val Fleuri": [VILLAGE, 28.0], "Ruines Antiques": [RUINS, 26.0],
    "Arène Céleste": [ARENA, 29.0], "Parc Néon": [PARK, 28.0], "Port des Nuages": [HARBOR, 26.0], "Station Solaire": [STATION, 26.0],
    "Marais Lumineux": [SWAMP, 28.0], "Volcan Ardent": [VOLCANO, 32.0],
}
const CELL := 45.0
const WHITE := Color(0.9, 0.92, 0.95)
const CYAN := Color(0.25, 0.9, 1.0)
const PINK := Color(1.0, 0.35, 0.75)

var chests: Array[Transform3D] = []
var loot_spots: Array[Vector3] = []
var jump_pads: Array[Vector3] = []
# Colonnes de vent : [pied, hauteur atteinte]
var lifts: Array[Dictionary] = []
var crystals: Array[Vector3] = []
var relic_spots: Array[Vector3] = []

var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _body := StaticBody3D.new()
var _kits := {}
var _props := {}
var _at := Transform3D.IDENTITY
var _light := false
var _trunks: Array[Vector4] = []
var _homes: Array[Vector3] = []   # x, z et rayon des maisons


func build(light := false) -> void:
    _light = light
    _rng.seed = 11
    _noise.seed = 7
    _noise.frequency = 0.018
    add_child(_body)
    _terrain()
    _water()
    _tower()
    _city()
    _forest()
    _peak()
    _desert()
    _lake()
    _village()
    _ruins()
    Regions.arena(self)
    Regions.park(self)
    Regions.harbor(self)
    Regions.station(self)
    Regions.swamp(self)
    Regions.volcano(self)
    _islets()
    _roadside()
    _free_loot()
    _flush()
    _wind()


# Écarte le butin tombé dans un tronc ou un rocher.
func _free_loot() -> void:
    for pad in jump_pads:
        _trunks.append(Vector4(pad.x, pad.y, pad.z, 1.7))
    for lift in lifts:
        _trunks.append(Vector4(lift["pos"].x, lift["pos"].y, lift["pos"].z, 1.7))
    for i in loot_spots.size():
        var spot := loot_spots[i]
        if _clear(spot):
            continue
        var grounded := absf(spot.y - ground(spot.x, spot.z)) < 0.3
        for k in 40:
            var q := Vector2.from_angle(k * 2.4) * (1.2 + k * 0.09)
            var other := Vector3(spot.x + q.x, spot.y, spot.z + q.y)
            if grounded:
                other.y = ground(other.x, other.z)
                if absf(other.y - spot.y) > q.length() * 0.6:
                    continue
            if _clear(other):
                loot_spots[i] = other
                break


func _clear(spot: Vector3) -> bool:
    for trunk in _trunks:
        if absf(spot.y - trunk.y) < 2.5 and Vector2(spot.x - trunk.x, spot.z - trunk.z).length() < trunk.w + 0.7:
            return false
    return true


# ---------- Relief ----------

func edge(a: float) -> float:
    return RADIUS + sin(a * 3.0) * 5.0 + sin(a * 7.0 + 1.0) * 3.0 + sin(a * 13.0) * 1.5


func _near(p: Vector2, place: Vector2, inner: float, outer: float) -> float:
    return 1.0 - smoothstep(inner, outer, p.distance_to(place))


func ground(x: float, z: float) -> float:
    var p := Vector2(x, z)
    var flat := 1.0 - _near(p, CENTER, 17.0, 32.0)
    flat *= 1.0 - _near(p, CITY, 34.0, 48.0)
    flat *= 1.0 - _near(p, VILLAGE, 25.0, 40.0)
    flat *= 1.0 - _near(p, RUINS, 22.0, 36.0)
    flat *= 1.0 - _near(p, LAKE, 24.0, 38.0)
    flat *= 1.0 - _near(p, ARENA, 29.0, 42.0)
    flat *= 1.0 - _near(p, PARK, 27.0, 40.0)
    flat *= 1.0 - _near(p, HARBOR, 28.0, 42.0)
    flat *= 1.0 - _near(p, STATION, 25.0, 38.0) * 0.9
    flat *= 1.0 - _near(p, SWAMP, 26.0, 40.0) * 0.7
    var h := _noise.get_noise_2d(x, z) * 11.0 * flat
    # Cône du volcan, creusé d'un cratère
    var v := p.distance_to(VOLCANO)
    if v < 36.0:
        h = lerpf(h, 0.0, 1.0 - smoothstep(24.0, 36.0, v)) + 19.0 * (1.0 - smoothstep(9.5, 34.0, v)) + _noise.get_noise_2d(x * 3.0, z * 3.0) * 1.6 * smoothstep(10.0, 16.0, v)
        h -= 7.0 * (1.0 - smoothstep(6.0, 10.5, v))
    var d := p.distance_to(PEAK)
    if d < 36.0:
        var rise := pow(1.0 - d / 36.0, 1.25)
        h += rise * 40.0 + _noise.get_noise_2d(x * 3.0, z * 3.0) * 7.0 * rise
        # Sentier taillé dans la pente : on monte au sommet à pied
        var path := _trail(p)
        h = lerpf(h, minf(27.0, 40.0 * pow(maxf(0.0, 1.0 - path.y / 36.0), 1.25)), 1.0 - smoothstep(3.4, 6.0, path.x))
        h = lerpf(h, 27.0, _near(p, PEAK, 7.0, 11.0))
    if p.distance_to(DESERT) < 40.0:
        h += sin(x * 0.24 + z * 0.1) * 0.7 * _near(p, DESERT, 20.0, 40.0)
    # Le lac et son canal vers le vide
    var out := LAKE.normalized()
    var along := clampf((p - LAKE).dot(out), 0.0, 90.0)
    var canal := p.distance_to(LAKE + out * along)
    h -= 1.0 * _near(p, LAKE, 14.0, 22.0) + (1.2 * (1.0 - smoothstep(3.0, 7.0, canal)) if along > 10.0 else 0.0)
    h -= 1.0 * _near(p, LAKE, 8.0, 17.0)
    return h


func is_lava(pos: Vector3) -> bool:
    return absf(pos.y - LAVA) < 0.7 and Vector2(pos.x, pos.z).distance_to(VOLCANO) < 9.2


# Sentier en spirale du Pic Givré : [distance au sentier, rayon du sentier à cet endroit]
func _trail(p: Vector2) -> Vector2:
    var offset := p - PEAK
    var d := offset.length()
    var best := Vector2(99.0, 36.0)
    for turn in 3:
        var t := (fposmod(offset.angle() - PI / 2.0, TAU) + turn * TAU) / (TAU * 1.35)
        if t > 1.0:
            break
        var r := lerpf(37.0, 8.0, t)
        if absf(d - r) < best.x:
            best = Vector2(absf(d - r), r)
    return best


func _road(p: Vector2) -> float:
    var best := 99.0
    for place: Vector2 in [CITY, FOREST, DESERT, LAKE, VILLAGE, RUINS, PEAK * 0.8, ARENA, PARK, HARBOR, SWAMP, VOLCANO * 0.82]:
        var dir := place.normalized()
        var t := clampf(p.dot(dir), 0.0, place.length())
        var bend := dir.orthogonal() * sin(t * 0.09) * 4.0
        best = minf(best, p.distance_to(dir * t + bend))
    return best


func _tint(p: Vector2, h: float, slope: float) -> Color:
    var color := Color(0.33, 0.62, 0.25).lerp(Color(0.5, 0.74, 0.3), _noise.get_noise_2d(p.x * 2.0 + 90.0, p.y * 2.0) * 0.5 + 0.5)
    color = color.lerp(Color(0.13, 0.4, 0.26), _near(p, FOREST, 26.0, 42.0) * 0.9)
    color = color.lerp(Color(0.93, 0.66, 0.38), _near(p, DESERT, 28.0, 42.0))
    color = color.lerp(Color(0.55, 0.62, 0.4), _near(p, RUINS, 14.0, 30.0) * 0.8)
    color = color.lerp(Color(0.95, 0.86, 0.62), _near(p, LAKE, 20.0, 27.0))
    color = color.lerp(Color(0.5, 0.79, 0.33), _near(p, VILLAGE, 20.0, 34.0) * 0.7)
    color = color.lerp(Color(0.42, 0.72, 0.36), _near(p, ARENA, 26.0, 34.0) * 0.8)
    color = color.lerp(Color(0.42, 0.4, 0.56), _near(p, PARK, 20.0, 30.0) * 0.7)
    color = color.lerp(Color(0.62, 0.7, 0.58), _near(p, STATION, 18.0, 30.0) * 0.8)
    color = color.lerp(Color(0.16, 0.36, 0.34), _near(p, SWAMP, 22.0, 36.0))
    color = color.lerp(Color(0.27, 0.22, 0.26), _near(p, VOLCANO, 27.0, 38.0))
    var road := 1.0 - smoothstep(1.8, 3.0, _road(p))
    color = color.lerp(Color(0.78, 0.66, 0.48), road * 0.85)
    color = color.lerp(Color(0.33, 0.36, 0.43), _near(p, CITY, 32.0, 35.0))
    color = color.lerp(Color(0.62, 0.66, 0.74), _near(p, CENTER, 16.0, 18.0))
    color = color.lerp(Color(0.46, 0.42, 0.46), smoothstep(0.55, 0.85, slope) * (1.0 - _near(p, DESERT, 28.0, 42.0) * 0.85))
    var snow := _near(p, PEAK, 24.0, 34.0) * smoothstep(3.0, 8.0, h)
    if p.distance_to(PEAK) < 36.0:
        snow *= 0.25 + 0.75 * smoothstep(1.6, 3.0, _trail(p).x)
        color = color.lerp(Color(0.7, 0.64, 0.6), 1.0 - smoothstep(1.6, 3.0, _trail(p).x))
    return color.lerp(Color(0.94, 0.97, 1.0), snow * (1.0 - smoothstep(1.3, 2.4, slope)))


func _terrain() -> void:
    var rings := 112
    var seg := 300
    var v := PackedVector3Array()
    for r in rings + 1:
        for s in seg:
            var a := TAU * s / seg
            var p := Vector2(cos(a), sin(a)) * (edge(a) * r / rings)
            v.append(Vector3(p.x, ground(p.x, p.y), p.y))
    var n := PackedVector3Array()
    var c := PackedColorArray()
    for r in rings + 1:
        for s in seg:
            var along := v[r * seg + (s + 1) % seg] - v[r * seg + (s + seg - 1) % seg]
            var out := v[mini(rings, r + 1) * seg + s] - v[maxi(0, r - 1) * seg + s]
            var normal := along.cross(out).normalized() if r > 0 else Vector3.UP
            if normal.y < 0.0:
                normal = -normal
            n.append(normal)
            var here := v[r * seg + s]
            c.append(_tint(Vector2(here.x, here.z), here.y, sqrt(maxf(0.0, 1.0 - normal.y * normal.y)) / maxf(0.2, normal.y)))
    var index := PackedInt32Array()
    var faces := PackedVector3Array()
    # Falaise et roche sous l'île
    var first := v.size()
    var levels := [[1.0, 0.0], [0.985, -4.0], [0.93, -11.0], [0.8, -21.0], [0.6, -38.0], [0.36, -58.0], [0.14, -80.0], [0.0, -92.0]]
    for k in levels.size():
        for s in seg:
            var a := TAU * s / seg
            var bump := _noise.get_noise_2d(cos(a) * 160.0, sin(a) * 160.0 + k * 33.0)
            var d: float = edge(a) * levels[k][0] * (1.0 + (bump * 0.13 if k > 0 else 0.0))
            var y: float = levels[k][1] + (bump * 7.0 if k > 1 else 0.0)
            if k == 0:
                y = ground(cos(a) * d, sin(a) * d)
            v.append(Vector3(cos(a) * d, y, sin(a) * d))
            n.append(Vector3(cos(a), -0.5 if k > 1 else 0.2, sin(a)).normalized())
            var rock := Color(0.5, 0.42, 0.4) if k % 2 == 0 else Color(0.4, 0.33, 0.36)
            c.append(rock.lerp(Color(0.3, 0.26, 0.42), k / 7.0) if k > 0 else Color(0.42, 0.4, 0.3))
    for k in levels.size() - 1:
        for s in seg:
            var a := first + k * seg + s
            var b := first + k * seg + (s + 1) % seg
            index.append_array([a, a + seg, b + seg, a, b + seg, b])
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.vertex_color_is_srgb = true
    mat.roughness = 1.0
    mat.metallic_specular = 0.1
    mat.albedo_color = Color(0.88, 0.88, 0.88)
    # Grain peint : casse l'aspect uni du sol
    var grain := NoiseTexture2D.new()
    grain.width = 256
    grain.height = 256
    grain.seamless = true
    var noise := FastNoiseLite.new()
    noise.frequency = 0.02
    noise.fractal_octaves = 4
    grain.noise = noise
    var ramp := Gradient.new()
    ramp.set_color(0, Color(0.72, 0.74, 0.76))
    ramp.set_color(1, Color(1, 1, 1))
    grain.color_ramp = ramp
    mat.albedo_texture = grain
    mat.uv1_triplanar = true
    mat.uv1_world_triplanar = true
    mat.uv1_scale = Vector3.ONE * 0.09
    # Un maillage par secteur : ce qui est derrière la caméra n'est pas dessiné
    _patch(v, n, c, index, mat)
    for k in index:
        faces.append(v[k])
    var sectors := 12
    for q in sectors:
        var part := PackedInt32Array()
        for r in rings:
            for s in range(q * seg / sectors, (q + 1) * seg / sectors):
                var a := r * seg + s
                var b := r * seg + (s + 1) % seg
                part.append_array([a, a + seg, b + seg, a, b + seg, b])
        _patch(v, n, c, part, mat)
        for k in part:
            faces.append(v[k])
    var shape := CollisionShape3D.new()
    var trimesh := ConcavePolygonShape3D.new()
    trimesh.set_faces(faces)
    trimesh.backface_collision = true
    shape.shape = trimesh
    _body.add_child(shape)


# Ne garde que les sommets utilisés par ce morceau.
func _patch(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, index: PackedInt32Array, mat: Material) -> void:
    var used := {}
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    var pv := PackedVector3Array()
    var pn := PackedVector3Array()
    var pc := PackedColorArray()
    var pi := PackedInt32Array()
    for k in index:
        if not used.has(k):
            used[k] = pv.size()
            pv.append(v[k])
            pn.append(n[k])
            pc.append(c[k])
        pi.append(used[k])
    arrays[Mesh.ARRAY_VERTEX] = pv
    arrays[Mesh.ARRAY_NORMAL] = pn
    arrays[Mesh.ARRAY_COLOR] = pc
    arrays[Mesh.ARRAY_INDEX] = pi
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    mesh.surface_set_material(0, mat)
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)


func _water() -> void:
    var shader := Shader.new()
    shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec3 deep : source_color = vec3(0.05, 0.42, 0.62);
uniform vec3 light : source_color = vec3(0.35, 0.86, 0.9);
uniform vec2 flow = vec2(0.03, 0.05);
uniform float stretch = 1.0;
float wave(vec2 p) { return sin(p.x + sin(p.y * 1.3)) * cos(p.y * 0.8 + sin(p.x * 0.7)); }
void fragment() {
    vec2 p = UV * vec2(40.0, 40.0 * stretch) + TIME * flow * 40.0;
    float w = wave(p) * 0.5 + wave(p * 2.3 + 4.0) * 0.5;
    float foam = smoothstep(0.62, 0.8, w);
    ALBEDO = mix(mix(deep, light, w * 0.35 + 0.35), vec3(1.0), foam * 0.65);
    ROUGHNESS = 0.15;
    ALPHA = 0.82;
}
"""
    var mat := ShaderMaterial.new()
    mat.shader = shader
    var lake := MeshInstance3D.new()
    var disc := PlaneMesh.new()
    disc.size = Vector2(50, 50)
    lake.mesh = disc
    lake.material_override = mat
    lake.position = Vector3(LAKE.x, WATER, LAKE.y)
    add_child(lake)
    var out := LAKE.normalized()
    var stop := edge(out.angle()) + 0.6
    var length := stop - LAKE.length() - 20.0
    var canal := MeshInstance3D.new()
    var strip := PlaneMesh.new()
    strip.size = Vector2(13, length)
    canal.mesh = strip
    canal.material_override = mat
    var mid := out * (stop - length / 2.0)
    canal.position = Vector3(mid.x, WATER - 0.02, mid.y)
    canal.rotation.y = -out.angle() + PI / 2.0
    add_child(canal)
    # Cascade
    var fall_mat := mat.duplicate() as ShaderMaterial
    fall_mat.set_shader_parameter("flow", Vector2(0.0, -0.45))
    fall_mat.set_shader_parameter("stretch", 0.35)
    fall_mat.set_shader_parameter("light", Color(0.75, 0.96, 1.0))
    var fall := MeshInstance3D.new()
    var sheet := PlaneMesh.new()
    sheet.orientation = PlaneMesh.FACE_Z
    sheet.size = Vector2(11, 90)
    fall.mesh = sheet
    fall.material_override = fall_mat
    fall.position = Vector3(out.x * stop, WATER - 45.0, out.y * stop)
    fall.rotation.y = -out.angle() + PI / 2.0
    add_child(fall)


# ---------- Construction ----------

func _kit() -> Kit:
    var o := _at.origin
    var key := Vector2i(floori(o.x / CELL), floori(o.z / CELL))
    if not _kits.has(key):
        _kits[key] = Kit.new()
    var kit: Kit = _kits[key]
    kit.xf = _at
    return kit


func place(x: float, y: float, z: float, angle := 0.0) -> void:
    _at = Transform3D(Basis(Vector3.UP, angle), Vector3(x, y, z))


func block(center: Vector3, size: Vector3, color: Color, solid := true, bevel := 0.0, mat := Kit.MATTE) -> void:
    _kit().box(center, size, color, bevel, mat)
    if solid:
        _solid(Transform3D(Basis.IDENTITY, center), size)


func _solid(local: Transform3D, size: Vector3) -> void:
    var shape := CollisionShape3D.new()
    var form := BoxShape3D.new()
    form.size = size
    shape.shape = form
    shape.transform = _at * local
    _body.add_child(shape)


func _pillar(center: Vector3, radius: float, height: float) -> void:
    var shape := CollisionShape3D.new()
    var form := CylinderShape3D.new()
    form.radius = radius
    form.height = height
    shape.shape = form
    shape.transform = _at * Transform3D(Basis.IDENTITY, center)
    _body.add_child(shape)


# Mur le long de x, percé d'ouvertures [début, largeur, bas, haut] ; vitre si bas > 0.
func _wall(from: Vector3, length: float, height: float, turned: bool, openings: Array, color: Color, trim: Color) -> void:
    var thick := 0.3
    var parts := []
    var cursor := 0.0
    for o: Array in openings:
        parts.append([cursor, o[0], 0.0, height])
        parts.append([o[0], o[0] + o[1], 0.0, o[2]])
        parts.append([o[0], o[0] + o[1], o[3], height])
        cursor = o[0] + o[1]
        # Encadrement
        var kit := _kit()
        for rail: Array in [[o[0] - 0.06, o[2], 0.12, o[3] - o[2]], [o[0] + o[1] - 0.06, o[2], 0.12, o[3] - o[2]], [o[0], o[3] - 0.06, o[1], 0.12]]:
            var c := Vector3(rail[0] + rail[2] / 2.0, rail[1] + rail[3] / 2.0, 0)
            var s := Vector3(rail[2], rail[3], thick + 0.12)
            kit.box(from + (Vector3(0, c.y, c.x) if turned else c), Vector3(s.z, s.y, s.x) if turned else s, trim)
        if o[2] > 0.0:
            var c := Vector3(o[0] + o[1] / 2.0, o[2], 0)
            var s := Vector3(o[1] + 0.3, 0.12, thick + 0.3)
            kit.box(from + (Vector3(0, c.y, c.x) if turned else c), Vector3(s.z, s.y, s.x) if turned else s, trim)
    parts.append([cursor, length, 0.0, height])
    for q: Array in parts:
        var w: float = q[1] - q[0]
        var h: float = q[3] - q[2]
        if w < 0.02 or h < 0.02:
            continue
        var c := Vector3((q[0] + q[1]) / 2.0, (q[2] + q[3]) / 2.0, 0)
        block(from + (Vector3(0, c.y, c.x) if turned else c), Vector3(thick, h, w) if turned else Vector3(w, h, thick), color)


# Maison visitable. toit : "pente", "plat" ou "neige".
func house(x: float, z: float, angle: float, w: float, d: float, floors: int, wall: Color, roof: Color, trim: Color, style := "pente") -> void:
    var base := ground(x, z)
    for corner: Vector2 in [Vector2(-w, -d), Vector2(w, -d), Vector2(-w, d), Vector2(w, d)]:
        var q := corner.rotated(-angle) / 2.0
        base = maxf(base, ground(x + q.x, z + q.y))
    _homes.append(Vector3(x, z, Vector2(w, d).length() / 2.0 + 0.8))
    place(x, base + 0.15, z, angle)
    var fh := 3.1
    block(Vector3(0, -1.0, 0), Vector3(w + 0.5, 2.0, d + 0.5), Color(0.55, 0.54, 0.56))
    # Perron : autant de marches qu'il en faut pour rejoindre le terrain
    for k in 16:
        var step := Vector3(0, -0.45 - k * 0.3, d / 2.0 + 0.8 + k * 0.62)
        block(step, Vector3(2.4, 0.6 if k == 0 else 1.2, 1.4), Color(0.62, 0.6, 0.6))
        var front := _at * (step + Vector3(0, 0, 0.9))
        if ground(front.x, front.z) > front.y - 0.35:
            break
    for f in floors:
        var y := f * fh
        var win := [w / 2.0 - 2.9, 1.3, 0.95, 2.2]
        var win2 := [w / 2.0 + 1.6, 1.3, 0.95, 2.2]
        var door := [w / 2.0 - 0.8, 1.6, 0.0, 2.4]
        _wall(Vector3(-w / 2.0, y, d / 2.0), w, fh, false, [win, door, win2] if f == 0 else [win, win2], wall, trim)
        _wall(Vector3(-w / 2.0, y, -d / 2.0), w, fh, false, [[w / 2.0 - 0.9, 1.8, 0.95, 2.2]], wall, trim)
        for s: float in [-1.0, 1.0]:
            _wall(Vector3(s * w / 2.0, y, -d / 2.0), d, fh, true, [[d / 2.0 - 0.75, 1.5, 0.95, 2.2]], wall, trim)
        if f < floors - 1:
            # Plancher avec trémie, escalier et sa rampe invisible
            var wood := Color(0.62, 0.43, 0.27)
            block(Vector3(0.75, y + fh - 0.1, 0), Vector3(w - 1.8, 0.2, d - 0.3), wood)
            block(Vector3(-w / 2.0 + 0.85, y + fh - 0.1, d / 2.0 - 0.7), Vector3(1.4, 0.2, 1.2), wood)
            var run := d - 2.6
            for k in 9:
                block(Vector3(-w / 2.0 + 0.85, y + (k + 0.5) * fh / 9.0, -d / 2.0 + 0.75 + (k + 0.5) * run / 9.0), Vector3(1.35, fh / 9.0, run / 9.0), wood.lightened(0.1), false)
            var slope := atan2(fh, run)
            _solid(Transform3D(Basis(Vector3.RIGHT, -slope), Vector3(-w / 2.0 + 0.85, y + fh / 2.0 - 0.12, -d / 2.0 + 0.75 + run / 2.0)), Vector3(1.35, 0.25, sqrt(fh * fh + run * run)))
    _furnish(w, d, floors, fh)
    var top := floors * fh
    if style == "plat":
        block(Vector3(0, top + 0.12, 0), Vector3(w + 0.4, 0.25, d + 0.4), roof)
        for s: float in [-1.0, 1.0]:
            block(Vector3(s * (w / 2.0 + 0.1), top + 0.5, 0), Vector3(0.25, 0.7, d + 0.4), trim)
            block(Vector3(0, top + 0.5, s * (d / 2.0 + 0.1)), Vector3(w + 0.4, 0.7, 0.25), trim)
    else:
        var rise := w * 0.36
        var half := w / 2.0 + 0.6
        var tilt := atan2(rise, half)
        var kit := _kit()
        for s: float in [-1.0, 1.0]:
            var local := Transform3D(Basis(Vector3.BACK, -s * tilt), Vector3(s * half / 2.0, top + rise / 2.0 + 0.02, 0))
            var size := Vector3(sqrt(half * half + rise * rise) + 0.12, 0.24, d + 1.2)
            kit.xf = _at * local
            kit.box(Vector3.ZERO, size, roof)
            # Tuiles en relief
            for k in 5:
                kit.box(Vector3((k - 2) * size.x / 5.0, 0.14, 0), Vector3(0.12, 0.07, size.z + 0.04), roof.lightened(0.1))
            if style == "neige":
                kit.box(Vector3(0, 0.2, 0), Vector3(size.x + 0.1, 0.22, size.z + 0.15), Color(0.95, 0.98, 1.0), 0.08)
            _solid(local, size)
        kit.xf = _at
        for s: float in [-1.0, 1.0]:
            # Pignon
            var part := kit._parts[Kit.MATTE]
            var z0 := s * d / 2.0
            for side: float in [-1.0, 1.0]:
                var a := kit.vert(part, Vector3(-w / 2.0, top, z0 + side * 0.15), Vector3(0, 0, side), wall)
                var b := kit.vert(part, Vector3(w / 2.0, top, z0 + side * 0.15), Vector3(0, 0, side), wall)
                var c := kit.vert(part, Vector3(0, top + rise * (w / 2.0) / half, z0 + side * 0.15), Vector3(0, 0, side), wall)
                kit.tri(part, a, b, c, Vector3(0, 0, side))
        kit.box(Vector3(w * 0.25, top + rise * 0.85, -d * 0.2), Vector3(0.9, rise * 1.1, 0.9), Color(0.6, 0.36, 0.3))
        kit.box(Vector3(w * 0.25, top + rise * 1.4, -d * 0.2), Vector3(1.1, 0.2, 1.1), trim)
    kit_lamp(Vector3(1.3, 2.2, d / 2.0 + 0.25))


func kit_lamp(pos: Vector3) -> void:
    var kit := _kit()
    kit.box(pos, Vector3(0.22, 0.34, 0.2), Color(0.15, 0.15, 0.2), 0.03)
    kit.box(pos, Vector3(0.24, 0.2, 0.14), Color(1.0, 0.86, 0.5), 0.0, Kit.GLOW)


func _furnish(w: float, d: float, floors: int, fh: float) -> void:
    var kit := _kit()
    var wood := Color(0.5, 0.33, 0.22)
    # Table, tapis, étagère, lit et canapé
    block(Vector3(w * 0.22, 0.42, -0.2), Vector3(1.5, 0.12, 0.95), wood, true, 0.03)
    kit.box(Vector3(w * 0.22, 0.2, -0.2), Vector3(0.3, 0.4, 0.3), wood.darkened(0.2))
    kit.box(Vector3(w * 0.1, 0.02, 0.1), Vector3(3.4, 0.04, 2.4), Color(0.72, 0.25, 0.3), 0.01)
    kit.box(Vector3(w * 0.1, 0.03, 0.1), Vector3(2.8, 0.04, 1.8), Color(0.93, 0.82, 0.62), 0.01)
    block(Vector3(w / 2.0 - 0.45, 1.0, -d / 2.0 + 0.9), Vector3(0.5, 2.0, 1.3), wood.lightened(0.08), true, 0.03)
    for k in 8:
        kit.box(Vector3(w / 2.0 - 0.72, 0.55 + (k / 4) * 0.62, -d / 2.0 + 0.5 + (k % 4) * 0.26), Vector3(0.1, 0.42, 0.18), Color.from_hsv(k * 0.13, 0.6, 0.85), 0.01)
    _loot(Vector3(w * 0.22, 0.5, -0.2))
    _chest(Vector3(w / 2.0 - 0.9, 0.0, d / 2.0 - 0.9) if _rng.randf() < 0.55 else Vector3(0.6, 0.0, -d / 2.0 + 0.75), 0.0 if _rng.randf() < 0.5 else PI)
    if floors > 1:
        var y := fh
        block(Vector3(w / 2.0 - 1.2, y + 0.3, -d / 2.0 + 1.5), Vector3(1.6, 0.45, 2.2), Color(0.35, 0.55, 0.85), true, 0.08)
        kit.box(Vector3(w / 2.0 - 1.2, y + 0.6, -d / 2.0 + 0.75), Vector3(1.1, 0.2, 0.5), WHITE, 0.07)
        kit.box(Vector3(w / 2.0 - 1.2, y + 0.65, -d / 2.0 + 0.35), Vector3(1.7, 1.2, 0.12), wood, 0.03)
        _loot(Vector3(w * 0.1, y, d * 0.2))
        if _rng.randf() < 0.6:
            _chest(Vector3(w / 2.0 - 0.9, y, d / 2.0 - 0.9), PI)


func _loot(local: Vector3) -> void:
    loot_spots.append(_at * local)


func _chest(local: Vector3, turn := 0.0) -> void:
    chests.append(_at * Transform3D(Basis(Vector3.UP, turn), local))


func _cone(center: Vector3, radius: float, height: float) -> void:
    var points := PackedVector3Array([Vector3(0, height / 2.0, 0)])
    for k in 12:
        points.append(Vector3(cos(k * TAU / 12.0) * radius, -height / 2.0, sin(k * TAU / 12.0) * radius))
    var shape := CollisionShape3D.new()
    var form := ConvexPolygonShape3D.new()
    form.points = points
    shape.shape = form
    shape.transform = _at * Transform3D(Basis.IDENTITY, center)
    _body.add_child(shape)


# Colonne de vent : porte jusqu'à « top » mètres au-dessus de l'endroit courant.
func _lift(local: Vector3, top: float) -> void:
    var foot := _at * local
    lifts.append({"pos": foot, "top": foot.y + top})
    var kit := _kit()
    kit.lathe(local + Vector3(0, -1.0, 0), Vector3.UP, [[0, 1.5], [1.08, 1.75], [1.14, 1.6], [1.14, 0.0]], Color(0.2, 0.24, 0.36), 18, Kit.METAL)
    kit.lathe(local + Vector3(0, 0.15, 0), Vector3.UP, [[0, 1.5], [0.02, 1.25]], CYAN, 18, Kit.GLOW)


func _wind() -> void:
    var shader := Shader.new()
    shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
void fragment() {
    float lane = fract(UV.x * 7.0 + sin(UV.y * 9.0) * 0.12);
    float streak = smoothstep(0.35, 0.0, abs(lane - 0.5)) * smoothstep(0.55, 1.0, sin(UV.y * 24.0 + TIME * 7.0 + floor(UV.x * 7.0) * 2.1));
    ALBEDO = vec3(0.6, 0.95, 1.0);
    ALPHA = (0.1 + streak * 0.55) * smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.94, UV.y);
}
"""
    var mat := ShaderMaterial.new()
    mat.shader = shader
    for lift in lifts:
        var height: float = lift["top"] - lift["pos"].y
        var tube := CylinderMesh.new()
        tube.top_radius = 1.5
        tube.bottom_radius = 1.4
        tube.height = height
        tube.radial_segments = 14
        tube.rings = 1
        tube.cap_top = false
        tube.cap_bottom = false
        var node := MeshInstance3D.new()
        node.mesh = tube
        node.material_override = mat
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        node.visibility_range_end = 140.0
        node.position = lift["pos"] + Vector3(0, height / 2.0, 0)
        add_child(node)


func _pad(x: float, y: float, z: float) -> void:
    place(x, y, z)
    jump_pads.append(Vector3(x, y, z))
    var kit := _kit()
    kit.lathe(Vector3(0, -1.6, 0), Vector3.UP, [[0, 1.2], [1.4, 1.7], [1.65, 1.6], [1.72, 1.45], [1.72, 0.0]], Color(0.2, 0.24, 0.36), 20, Kit.METAL)
    _pillar(Vector3(0, -0.4, 0), 1.6, 1.0)
    kit.lathe(Vector3(0, 0.13, 0), Vector3.UP, [[0, 1.3], [0.02, 1.05], [0.02, 0.95]], CYAN, 20, Kit.GLOW)
    kit.lathe(Vector3(0, 0.14, 0), Vector3.UP, [[0, 0.6], [0.02, 0.0]], PINK, 20, Kit.GLOW)


# ---------- Régions ----------

func _tower() -> void:
    place(0, 0, 0)
    var kit := _kit()
    var dark := Color(0.2, 0.26, 0.4)
    var h := 34.0
    kit.lathe(Vector3(0, -0.5, 0), Vector3.UP, [[0, 17.5], [0.7, 17.5], [0.7, 16.8], [0.62, 16.8], [0.62, 0.0]], Color(0.7, 0.74, 0.82), 48)
    kit.lathe(Vector3(0, 0.14, 0), Vector3.UP, [[0, 13.0], [0.03, 12.7]], CYAN, 48, Kit.GLOW)
    _pillar(Vector3(0, -0.4, 0), 17.4, 1.06)
    # Fût élancé, anneaux lumineux et couronne
    kit.lathe(Vector3(0, 0, 0), Vector3.UP, [[0, 5.6], [1.2, 5.2], [2.0, 4.2], [12, 3.6], [24, 3.7], [30, 4.4], [32, 6.6], [33.2, 7.6], [34.0, 7.8], [34.0, 0.0]], Color(0.86, 0.89, 0.95), 28)
    for k in 8:
        var a := k * TAU / 8.0
        var d := Vector3(cos(a), 0, sin(a))
        kit.tube([d * 5.3 + Vector3(0, 0.4, 0), d * 4.1 + Vector3(0, 6, 0), d * 3.85 + Vector3(0, 18, 0), d * 4.2 + Vector3(0, 28, 0), d * 7.4 + Vector3(0, 32.8, 0)], [0.4, 0.28, 0.24, 0.28, 0.42], dark, 8, Kit.METAL)
    for y: float in [7.0, 14.0, 21.0, 28.0]:
        kit.lathe(Vector3(0, y, 0), Vector3.UP, [[0, 3.9], [0.1, 4.25], [0.45, 4.25], [0.55, 3.9]], CYAN, 28, Kit.GLOW)
    _pillar(Vector3(0, 15.5, 0), 3.9, 31)
    _pillar(Vector3(0, 33.2, 0), 7.7, 1.6)
    # Phare holographique au sommet
    kit.lathe(Vector3(0, h, 0), Vector3.UP, [[0, 1.6], [0.5, 1.4], [0.6, 0.6], [3.2, 0.35], [3.2, 0.0]], dark, 18, Kit.METAL)
    kit.loft([[Vector3(0, h + 3.6, 0), 0.02, 0.02, CYAN], [Vector3(0, h + 5.4, 0), 1.0, 1.0, CYAN], [Vector3(0, h + 9.0, 0), 0.02, 0.02, Color.WHITE]], 6, Vector3.RIGHT, Vector3.BACK, Kit.GLOW)
    _pillar(Vector3(0, h + 1.5, 0), 1.2, 3.0)
    for k in 10:
        var a := k * TAU / 10.0
        block(Vector3(cos(a) * 7.4, h + 0.45, sin(a) * 7.4), Vector3(0.25, 0.9, 0.25), dark, false)
    for k in 3:
        var a := k * TAU / 3.0 + 0.4
        _chest(Vector3(cos(a) * 4.6, h, sin(a) * 4.6), -a + PI / 2.0)
        _loot(Vector3(cos(a + 1.0) * 5.0, h, sin(a + 1.0) * 5.0))
    # Rampe en spirale : elle s'écarte du fût en haut pour déboucher sur la terrasse
    var last := 92
    var points: Array[Vector3] = []
    for k in last + 1:
        var t := k / float(last)
        var a := t * TAU * 3.25
        var r := 6.5 + 3.3 * smoothstep(0.72, 0.9, t)
        points.append(Vector3(cos(a) * r, lerpf(0.05, h, minf(1.0, t * 1.02)), sin(a) * r))
    for k in last:
        var a := points[k]
        var b := points[k + 1]
        _at = Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP), (a + b) / 2.0 - Vector3(0, 0.17, 0))
        if a.y > h - 3.0:
            # Les derniers mètres touchent la terrasse : plus aucun vide entre les deux
            block(Vector3(0.75, 0, 0), Vector3(4.2, 0.35, a.distance_to(b) + 0.6), Color(0.75, 0.8, 0.88), true, 0.0)
            continue
        block(Vector3.ZERO, Vector3(2.7, 0.35, a.distance_to(b) + 0.5), Color(0.75, 0.8, 0.88), true, 0.0)
        block(Vector3(1.28, 0.06, 0), Vector3(0.12, 0.38, a.distance_to(b) + 0.3), CYAN if k % 6 < 3 else PINK, false, 0.0, Kit.GLOW)
    var top := points[last]
    _at = Transform3D(Basis(Vector3.UP, -Vector2(top.x, top.z).angle()), Vector3(top.x, h - 0.18, top.z))
    block(Vector3(-0.6, 0, 0.6), Vector3(5.0, 0.35, 3.6), Color(0.86, 0.89, 0.95), true, 0.05)
    place(0, 0, 0)
    _lift(Vector3(cos(2.4) * 11.2, 0.2, sin(2.4) * 11.2), h + 2.5)
    for k in 6:
        var a := k * TAU / 6.0 + 0.3
        var p := Vector2.from_angle(a) * 14.6
        prop("banc", p.x, 0.15, p.y, -a + PI / 2.0)
        prop("rond", cos(a + 0.5) * 15.2, 0.1, sin(a + 0.5) * 15.2, a, 0.75)
    for k in 4:
        var a := k * TAU / 4.0 + 0.8
        place(cos(a) * 11.5, 0.2, sin(a) * 11.5, -a)
        _loot(Vector3.ZERO)


func _city() -> void:
    var walls := [Color(0.62, 0.7, 0.82), Color(0.36, 0.44, 0.6), Color(0.85, 0.82, 0.78), Color(0.28, 0.32, 0.45)]
    var k := 0
    for ix in range(-1, 2):
        for iz in range(-1, 2):
            var x := CITY.x + ix * 20.0
            var z := CITY.y + iz * 20.0
            place(x, 0, z)
            block(Vector3(0, 0.02, 0), Vector3(15.5, 0.24, 15.5), Color(0.66, 0.69, 0.75), true, 0.05)
            if ix == 0 and iz == 0:
                _plaza(x, z)
            elif (ix + iz) % 2 == 0:
                _skyscraper(x, z, 10.5, [19.0, 27.0, 23.0, 32.0][k % 4], walls[k % 4], k)
                k += 1
            else:
                house(x, z, [0.0, PI / 2.0, PI, -PI / 2.0][(k + iz) & 3], 11.0, 9.5, 2 if ix != 0 else 3, walls[(k + 1) % 4], Color(0.3, 0.33, 0.42), Color(0.18, 0.21, 0.3), "plat")
                var sign_y := 5.0 if ix != 0 else 7.6
                place(x, 0, z)
                block(Vector3(6.6, sign_y, 3), Vector3(0.2, 3.2, 1.3), Color(0.1, 0.1, 0.16), false, 0.05)
                block(Vector3(6.72, sign_y, 3), Vector3(0.06, 2.8, 0.9), PINK if k % 2 == 0 else CYAN, false, 0.0, Kit.GLOW)
    # Marquage au sol, voitures, lampadaires
    for side: float in [-10.0, 10.0]:
        for i in 9:
            var t := -28.0 + i * 7.0
            place(CITY.x + side, 0, CITY.y + t)
            block(Vector3(0, 0.03, 0), Vector3(0.25, 0.04, 2.6), Color(0.95, 0.9, 0.6), false)
            place(CITY.x + t, 0, CITY.y + side)
            block(Vector3(0, 0.03, 0), Vector3(2.6, 0.04, 0.25), Color(0.95, 0.9, 0.6), false)
        for i in 4:
            var t := -24.0 + i * 16.0
            prop("lampadaire", CITY.x + side - 2.6, 0.1, CITY.y + t, 0.0)
            prop("lampadaire", CITY.x + t, 0.1, CITY.y + side + 2.6, PI / 2.0)
        for i in 3:
            car(CITY.x + side + (1.4 if i % 2 == 0 else -1.4), CITY.y - 21.0 + i * 19.0 + side * 0.4, 0.0 if i % 2 == 0 else PI, i + int(side))
    for p: Vector2 in [Vector2(-10, -10), Vector2(10, 10)]:
        _pad(CITY.x + p.x, 0.1, CITY.y + p.y)
    for p: Vector2 in [Vector2(29, 27), Vector2(-29, 24), Vector2(27, -29)]:
        for i in 3:
            _container(CITY.x + p.x + (i % 2) * 2.8, i / 2 * 2.6, CITY.y + p.y, 0.1 * i, i + int(p.x))


func _plaza(x: float, z: float) -> void:
    place(x, 0.14, z)
    var kit := _kit()
    kit.lathe(Vector3.ZERO, Vector3.UP, [[0, 4.2], [0.7, 4.2], [0.75, 3.8], [0.4, 3.8]], Color(0.8, 0.84, 0.9), 28)
    kit.lathe(Vector3(0, 0.45, 0), Vector3.UP, [[0, 3.8], [0.01, 0.0]], Color(0.3, 0.8, 0.95), 28)
    _pillar(Vector3(0, 0.35, 0), 4.2, 0.7)
    # Sculpture : anneaux entrelacés
    for i in 3:
        var a := i * PI / 3.0
        var path := []
        var radii := []
        for s in 25:
            var t := s * TAU / 24.0
            path.append(Vector3(0, 3.4, 0) + Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.5) * Vector3(cos(t) * 2.2, sin(t) * 2.2, 0))
            radii.append(0.14)
        kit.tube(path, radii, [CYAN, PINK, Color(1, 0.8, 0.3)][i], 8, Kit.GLOW)
    for i in 4:
        var a := i * PI / 2.0 + PI / 4.0
        prop("rond", x + cos(a) * 6.8, 0.1, z + sin(a) * 6.8, a, 0.7)
        prop("banc", x + cos(a + 0.78) * 5.9, 0.14, z + sin(a + 0.78) * 5.9, -a - 0.78 + PI / 2.0)
    place(x, 0.14, z)
    _chest(Vector3(0, 0, 5.6), 0.0)
    _loot(Vector3(5.6, 0, 1.5))
    _loot(Vector3(-5.6, 0, -1.5))


func _skyscraper(x: float, z: float, w: float, h: float, wall: Color, k: int) -> void:
    place(x, 0.1, z, (k % 4) * PI / 2.0)
    var glass := Color(0.32, 0.62, 0.85)
    var lit := Color(1.0, 0.86, 0.55)
    var hall := 4.0
    # Hall d'entrée ouvert sur deux côtés
    _wall(Vector3(-w / 2.0, 0, w / 2.0), w, hall, false, [[1.6, 2.2, 0.0, 3.0], [w - 3.8, 2.2, 0.0, 3.0]], wall, Color(0.15, 0.18, 0.26))
    _wall(Vector3(-w / 2.0, 0, -w / 2.0), w, hall, false, [[w / 2.0 - 1.1, 2.2, 0.0, 3.0]], wall, Color(0.15, 0.18, 0.26))
    for s: float in [-1.0, 1.0]:
        _wall(Vector3(s * w / 2.0, 0, -w / 2.0), w, hall, true, [[w / 2.0 - 1.4, 2.8, 0.9, 2.8]], wall, Color(0.15, 0.18, 0.26))
    block(Vector3(0, 0.6, -1.0), Vector3(3.2, 1.1, 0.9), Color(0.22, 0.26, 0.38), true, 0.08)
    block(Vector3(0, 0.65, -0.53), Vector3(2.8, 0.1, 0.04), CYAN, false, 0.0, Kit.GLOW)
    _chest(Vector3(-w / 2.0 + 1.3, 0, -w / 2.0 + 1.3), 0.6)
    _loot(Vector3(w / 2.0 - 1.4, 0, 0.0))
    # Tour pleine au-dessus
    block(Vector3(0, (h + hall) / 2.0, 0), Vector3(w, h - hall, w), wall, true, 0.12)
    var kit := _kit()
    var rows := int((h - hall - 1.0) / 2.3)
    for r in rows:
        var y := hall + 1.4 + r * 2.3
        for s: float in [-1.0, 1.0]:
            for c in 3:
                var o := (c - 1) * w / 3.2
                var on := (r * r * 7 + c * 5 + r * c * 3 + k * 3 + int(s)) % 6 == 0
                var tint := lit if on else glass.darkened(0.12 * ((r + c) % 3))
                var mat := Kit.GLOW if on else Kit.METAL
                kit.box(Vector3(o, y, s * (w / 2.0 + 0.01)), Vector3(w / 3.2 - 0.5, 1.5, 0.1), tint, 0.0, mat)
                kit.box(Vector3(s * (w / 2.0 + 0.01), y, o), Vector3(0.1, 1.5, w / 3.2 - 0.5), tint, 0.0, mat)
    for s: float in [-1.0, 1.0]:
        for t: float in [-1.0, 1.0]:
            kit.box(Vector3(s * w / 2.0, h / 2.0, t * w / 2.0), Vector3(0.5, h, 0.5), wall.darkened(0.3), 0.06)
    var neon := CYAN if k % 2 == 0 else PINK
    for y: float in [hall, h]:
        kit.box(Vector3(0, y, 0), Vector3(w + 0.5, 0.35, w + 0.5), wall.darkened(0.35), 0.05)
        for s: float in [-1.0, 1.0]:
            kit.box(Vector3(0, y - 0.26, s * w / 2.0), Vector3(w + 0.35, 0.12, 0.35), neon, 0.0, Kit.GLOW)
            kit.box(Vector3(s * w / 2.0, y - 0.26, 0), Vector3(0.35, 0.12, w + 0.35), neon, 0.0, Kit.GLOW)
    for s: float in [-1.0, 1.0]:
        block(Vector3(s * w / 2.0, h + 0.5, 0), Vector3(0.3, 0.7, w + 0.3), wall.darkened(0.25))
        block(Vector3(0, h + 0.5, s * w / 2.0), Vector3(w + 0.3, 0.7, 0.3), wall.darkened(0.25))
    block(Vector3(w * 0.22, h + 0.9, -w * 0.2), Vector3(2.6, 1.6, 2.2), Color(0.5, 0.53, 0.6), true, 0.08)
    kit.lathe(Vector3(w * 0.22, h + 1.7, -w * 0.2), Vector3.UP, [[0, 0.8], [0.15, 0.8], [0.15, 0.0]], Color(0.2, 0.22, 0.3), 14)
    kit.tube([Vector3(-w * 0.3, h, w * 0.3), Vector3(-w * 0.3, h + 5.0, w * 0.3)], [0.12, 0.05], Color(0.6, 0.64, 0.7), 6, Kit.METAL)
    kit.ball(Vector3(-w * 0.3, h + 5.1, w * 0.3), Vector3.ONE * 0.2, Color(1, 0.25, 0.3), 8, 6, Kit.GLOW)
    _chest(Vector3(-w * 0.2, h + 0.18, -w * 0.25), 0.0)
    _loot(Vector3(w * 0.25, h + 0.18, w * 0.25))
    _lift(Vector3(0, 0.1, w / 2.0 + 1.75), h + 2.4)


func car(x: float, z: float, angle: float, k: int) -> void:
    place(x, ground(x, z) + 0.05, z, angle)
    var kit := _kit()
    var paint: Color = [Color(0.9, 0.22, 0.25), Color(0.95, 0.75, 0.15), Color(0.2, 0.55, 0.95), Color(0.9, 0.92, 0.95), Color(0.2, 0.75, 0.55)][absi(k) % 5]
    kit.extrude([[-2.1, 0.35], [-2.15, 0.6], [-1.95, 0.78], [-0.95, 0.88], [1.75, 0.92], [2.1, 0.82], [2.15, 0.4], [1.9, 0.3], [-1.9, 0.3]], 0.92, paint, 0.1)
    kit.extrude([[-1.0, 0.86], [-0.35, 1.36], [0.95, 1.4], [1.6, 0.9]], 0.76, Color(0.08, 0.12, 0.2), 0.12, Kit.METAL)
    kit.extrude([[-0.3, 1.33], [-0.2, 1.42], [0.85, 1.45], [1.0, 1.36]], 0.68, paint, 0.05)
    for s: float in [-1.0, 1.0]:
        kit.box(Vector3(s * 0.62, 0.64, -2.12), Vector3(0.42, 0.12, 0.08), Color(1, 1, 0.85), 0.0, Kit.GLOW)
        kit.box(Vector3(s * 0.62, 0.7, 2.13), Vector3(0.42, 0.1, 0.06), Color(1, 0.15, 0.2), 0.0, Kit.GLOW)
        for t: float in [-1.35, 1.3]:
            kit.lathe(Vector3(s * 0.72, 0.36, t), Vector3(s, 0, 0), [[0, 0.36], [0.24, 0.36], [0.26, 0.24], [0.22, 0.22], [0.22, 0.0]], Color(0.1, 0.1, 0.13), 14)
            kit.lathe(Vector3(s * 0.9, 0.36, t), Vector3(s, 0, 0), [[0.0, 0.21], [0.05, 0.12], [0.05, 0.0]], Color(0.75, 0.78, 0.85), 10, Kit.METAL)
    _solid(Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)), Vector3(1.85, 1.1, 4.2))
    _solid(Transform3D(Basis.IDENTITY, Vector3(0, 1.1, 0.3)), Vector3(1.5, 0.65, 1.8))


func _container(x: float, y: float, z: float, angle: float, k: int) -> void:
    place(x, ground(x, z) + y, z, angle)
    var paint: Color = [Color(0.85, 0.35, 0.2), Color(0.2, 0.5, 0.75), Color(0.25, 0.6, 0.45)][absi(k) % 3]
    block(Vector3(0, 1.3, 0), Vector3(2.5, 2.6, 6.0), paint, true, 0.06)
    var kit := _kit()
    for i in 11:
        kit.box(Vector3(0, 1.3, -2.7 + i * 0.54), Vector3(2.62, 2.3, 0.2), paint.darkened(0.15), 0.03)


func _forest() -> void:
    var spots := _scatter(FOREST, 35.0, 88, 3.9, 0.0)
    for i in spots.size():
        var p := spots[i]
        var kind := "geant" if i % 13 == 3 else ("pin" if i % 3 != 0 else "rond")
        prop(kind, p.x, ground(p.x, p.y) - 0.15, p.y, i * 1.7, _rng.randf_range(0.85, 1.35))
    for i in 46:
        var p := _in_disc(FOREST, 35.0)
        prop(["champignon", "buisson", "rocher", "fougere"][i % 4], p.x, ground(p.x, p.y), p.y, i * 2.1, _rng.randf_range(0.7, 1.4))
    for q: Array in [[-14.0, 6.0, 0.6], [13.0, -12.0, -0.9], [4.0, 20.0, 2.6]]:
        house(FOREST.x + q[0], FOREST.y + q[1], q[2], 8.4, 7.4, 1, Color(0.5, 0.34, 0.22), Color(0.22, 0.42, 0.33), Color(0.32, 0.2, 0.13))
    # Tour de guet
    var x := FOREST.x + 2.0
    var z := FOREST.y - 2.0
    place(x, ground(x, z), z, 0.3)
    var wood := Color(0.48, 0.32, 0.2)
    for sx: float in [-1.6, 1.6]:
        for sz: float in [-1.6, 1.6]:
            block(Vector3(sx, 5.0, sz), Vector3(0.35, 11.0, 0.35), wood)
    for y: float in [3.0, 6.4, 9.8]:
        block(Vector3(0, y, 0), Vector3(4.6, 0.25, 4.6), wood.lightened(0.12), true, 0.04)
    block(Vector3(0, 12.6, 0), Vector3(5.2, 0.25, 5.2), Color(0.22, 0.42, 0.33), true, 0.05)
    for s: float in [-1.0, 1.0]:
        block(Vector3(s * 2.2, 10.4, 0), Vector3(0.12, 0.9, 4.5), wood, true)
        block(Vector3(s * 1.7, 11.2, s * 1.7), Vector3(0.25, 2.8, 0.25), wood, false)
        block(Vector3(-s * 1.7, 11.2, s * 1.7), Vector3(0.25, 2.8, 0.25), wood, false)
    _chest(Vector3(0, 9.93, -1.2))
    _loot(Vector3(0.8, 6.53, 0.6))
    var foot := _at * Vector3(0, 0, -3.7)
    var roof := _at.origin.y + 10.55
    place(foot.x, ground(foot.x, foot.z) + 0.1, foot.z)
    _lift(Vector3.ZERO, roof - _at.origin.y)
    _pad(x + 6.5, ground(x + 6.5, z + 2.0) + 0.15, z + 2.0)
    for i in 7:
        var p := _calm(FOREST, 30.0)
        place(p.x, ground(p.x, p.y), p.y, i)
        if i < 2:
            _chest(Vector3.ZERO)
        else:
            _loot(Vector3.ZERO)


func _peak() -> void:
    for p in _scatter(PEAK, 33.0, 60, 4.0, 13.0):
        if _trail(p).x < 4.4:
            continue
        var h := ground(p.x, p.y)
        prop("sapin_neige" if h > 5.0 else "pin", p.x, h - 0.25, p.y, p.x, _rng.randf_range(0.8, 1.35))
    for i in 26:
        var p := _in_disc(PEAK, 32.0)
        if _trail(p).x < 5.6:
            continue
        prop("rocher" if i % 3 else "cristal", p.x, ground(p.x, p.y) - 0.2, p.y, i * 1.3, _rng.randf_range(0.8, 2.2))
    house(PEAK.x, PEAK.y, 0.2, 9.6, 8.4, 2, Color(0.55, 0.36, 0.24), Color(0.5, 0.2, 0.2), Color(0.35, 0.22, 0.15), "neige")
    house(PEAK.x + 22.0, PEAK.y + 15.0, -1.0, 7.8, 7.0, 1, Color(0.62, 0.44, 0.3), Color(0.3, 0.36, 0.5), Color(0.35, 0.22, 0.15), "neige")
    # Antenne au sommet
    place(PEAK.x + 7.0, 27.0, PEAK.y + 5.0)
    _chest(Vector3(0, 0.1, 1.5), PI)
    for q: Vector2 in [Vector2(-16, 14), Vector2(12, 24)]:
        var x := PEAK.x + q.x
        var z := PEAK.y + q.y
        _pad(x, ground(x, z) + 0.2, z)
    for i in 5:
        var p := _calm(PEAK, 28.0)
        place(p.x, ground(p.x, p.y), p.y)
        _loot(Vector3.ZERO)


func _mesa(x: float, z: float, r: float, h: float) -> void:
    place(x, ground(x, z) - 1.0, z, x)
    var kit := _kit()
    var bands := [Color(0.72, 0.32, 0.2), Color(0.88, 0.48, 0.28), Color(0.66, 0.28, 0.2), Color(0.93, 0.58, 0.34)]
    var rings := []
    var count := 9
    for k in count:
        var t := k / float(count - 1)
        var radius := r * (1.18 - 0.2 * t + 0.07 * sin(k * 2.3))
        rings.append([Vector3(sin(k * 1.7) * 0.3, t * h, cos(k * 1.3) * 0.3), radius, radius * 0.86, bands[k % 4], null, 2.8])
    rings.append([Vector3(0, h + 0.02, 0), r * 0.9, r * 0.78, Color(0.95, 0.66, 0.4), null, 2.8])
    kit.loft(rings, 14)
    _solid(Transform3D(Basis.IDENTITY, Vector3(0, h / 2.0, 0)), Vector3(r * 1.85, h, r * 1.5))
    _solid(Transform3D(Basis(Vector3.UP, 0.7), Vector3(0, h / 2.0, 0)), Vector3(r * 1.5, h, r * 1.5))


func _desert() -> void:
    _mesa(DESERT.x + 20.0, DESERT.y - 14.0, 6.5, 13.0)
    _mesa(DESERT.x - 18.0, DESERT.y + 16.0, 5.0, 10.0)
    _mesa(DESERT.x + 8.0, DESERT.y + 24.0, 7.0, 16.0)
    for q: Array in [[20.0, -14.0, 12.0, 6.5], [-18.0, 16.0, 9.0, 5.0], [8.0, 24.0, 15.0, 7.0]]:
        var x: float = DESERT.x + q[0]
        var z: float = DESERT.y + q[1]
        place(x, ground(x, z) + q[2], z)
        _chest(Vector3(1, 0, 0), 0.4)
        _loot(Vector3(-1.6, 0, 1))
        var side: Vector2 = (Vector2.from_angle(2.2) if q[0] > 0.0 else Vector2.from_angle(-1.0)) * (q[3] * 1.22 + 1.2)
        var foot := ground(x + side.x, z + side.y)
        place(x + side.x, foot + 0.1, z + side.y)
        _lift(Vector3.ZERO, ground(x, z) + q[2] - foot + 3.0)
    # Arche naturelle
    var ax := DESERT.x + 2.0
    var az := DESERT.y - 20.0
    place(ax, ground(ax, az) - 0.6, az, 0.4)
    var path := []
    var radii := []
    for s in 13:
        var a := PI * s / 12.0
        path.append(Vector3(cos(a) * 8.0, sin(a) * 9.0, 0))
        radii.append(1.9 - sin(a) * 0.6)
    _kit().tube(path, radii, Color(0.82, 0.42, 0.26), 10, Kit.MATTE, 1.0, Color(0.7, 0.32, 0.22))
    for s in 12:
        var a: Vector3 = path[s]
        var b: Vector3 = path[s + 1]
        _solid(Transform3D(Basis(Vector3.BACK, (b - a).angle_to(Vector3.UP) * (1.0 if b.x < a.x else -1.0)), (a + b) / 2.0), Vector3(2.4, a.distance_to(b) + 0.4, 2.4))
    # Avant-poste minier
    house(DESERT.x - 4.0, DESERT.y - 2.0, 0.5, 9.0, 8.0, 2, Color(0.92, 0.78, 0.58), Color(0.72, 0.4, 0.26), Color(0.45, 0.28, 0.2), "plat")
    house(DESERT.x + 10.0, DESERT.y + 5.0, -1.1, 7.6, 7.0, 1, Color(0.88, 0.7, 0.5), Color(0.66, 0.35, 0.24), Color(0.3, 0.55, 0.6), "plat")
    _container(DESERT.x + 2.0, 0.0, DESERT.y + 10.0, 1.0, 0)
    car(DESERT.x - 13.0, DESERT.y - 7.0, 1.9, 1)
    for p in _scatter(DESERT, 33.0, 30, 4.0, 0.0):
        prop("cactus", p.x, ground(p.x, p.y) - 0.1, p.y, p.x, _rng.randf_range(0.7, 1.3))
    for i in 22:
        var p := _in_disc(DESERT, 34.0)
        prop("rocher_rouge", p.x, ground(p.x, p.y) - 0.2, p.y, i, _rng.randf_range(0.6, 2.0))
    _pad(DESERT.x - 10.0, ground(DESERT.x - 10.0, DESERT.y + 14.0) + 0.15, DESERT.y + 14.0)
    _pad(DESERT.x + 13.0, ground(DESERT.x + 13.0, DESERT.y - 8.0) + 0.15, DESERT.y - 8.0)


func _lake() -> void:
    # Îlot central relié par un ponton
    place(LAKE.x, WATER - 1.4, LAKE.y)
    var kit := _kit()
    kit.loft([[Vector3(0, 0, 0), 6.5, 6.5, Color(0.9, 0.8, 0.56)], [Vector3(0, 1.3, 0), 5.6, 5.6, Color(0.95, 0.86, 0.62)], [Vector3(0, 1.9, 0), 4.2, 4.2, Color(0.48, 0.74, 0.33)], [Vector3(0, 2.1, 0), 2.5, 2.5, Color(0.5, 0.78, 0.35)]], 22)
    _pillar(Vector3(0, 0.9, 0), 4.7, 2.0)
    _chest(Vector3(0, 2.0, 1.4))
    for i in 4:
        var a := i * 1.6
        prop("palmier", LAKE.x + cos(a) * 3.0, WATER + 0.4, LAKE.y + sin(a) * 3.0, a, 1.0 + i * 0.08)
    var wood := Color(0.6, 0.42, 0.27)
    var toward := -LAKE.normalized()
    for i in 12:
        var p := LAKE + toward * (5.0 + i * 1.9)
        place(p.x, WATER + 0.75, p.y, -toward.angle())
        block(Vector3.ZERO, Vector3(1.8, 0.16, 2.6), wood.lightened((i % 3) * 0.05), true, 0.03)
        if i % 3 == 0:
            for s: float in [-1.2, 1.2]:
                block(Vector3(0, -0.2, s), Vector3(0.22, 2.2, 0.22), wood.darkened(0.3), false)
    for i in 13:
        var a := i * TAU / 13.0
        var p := LAKE + Vector2.from_angle(a) * (22.5 + sin(i * 2.0) * 1.8)
        if p.dot(LAKE.normalized()) > LAKE.length() + 17.0:
            continue
        prop("palmier" if i % 3 else "parasol", p.x, ground(p.x, p.y) - 0.05, p.y, a * 3.0, _rng.randf_range(0.85, 1.2))
    house(LAKE.x - 23.0, LAKE.y - 13.0, 0.9, 8.6, 7.6, 1, Color(0.95, 0.93, 0.88), Color(0.15, 0.6, 0.68), Color(0.2, 0.45, 0.6))
    house(LAKE.x + 22.0, LAKE.y - 13.0, -0.9, 8.6, 7.6, 2, Color(0.98, 0.86, 0.7), Color(0.9, 0.45, 0.35), Color(0.95, 0.95, 0.95))
    _pad(LAKE.x - 8.0, ground(LAKE.x - 8.0, LAKE.y - 23.0) + 0.15, LAKE.y - 23.0)
    for i in 4:
        var p := LAKE + Vector2.from_angle(PI + i * 0.8) * 20.0
        place(p.x, ground(p.x, p.y), p.y)
        _loot(Vector3.ZERO)


func _village() -> void:
    var walls := [Color(0.97, 0.93, 0.85), Color(0.7, 0.86, 0.9), Color(0.98, 0.82, 0.72), Color(0.86, 0.9, 0.72)]
    var roofs := [Color(0.82, 0.32, 0.25), Color(0.28, 0.42, 0.65), Color(0.55, 0.32, 0.5), Color(0.85, 0.5, 0.2)]
    var spots := [[-15.0, -10.0, 0.4, 2], [2.0, -17.0, 0.0, 1], [17.0, -8.0, -0.6, 2], [-17.0, 9.0, 1.7, 1], [16.0, 12.0, -1.8, 1]]
    for i in spots.size():
        var q: Array = spots[i]
        house(VILLAGE.x + q[0], VILLAGE.y + q[1], q[2], 9.4 if q[3] == 2 else 8.2, 8.4, q[3], walls[i % 4], roofs[i % 4], Color(0.42, 0.28, 0.2) if i % 2 else Color(0.96, 0.96, 0.96))
    # Moulin à vent
    place(VILLAGE.x, ground(VILLAGE.x, VILLAGE.y + 17.0), VILLAGE.y + 17.0, PI)
    var kit := _kit()
    kit.lathe(Vector3(0, -0.5, 0), Vector3.UP, [[0, 3.5], [1.2, 3.4], [1.2, 3.1], [10.0, 2.1], [10.0, 2.5], [10.5, 2.5]], Color(0.96, 0.92, 0.84), 18)
    kit.lathe(Vector3(0, 10.0, 0), Vector3.UP, [[0, 2.7], [2.8, 0.1], [2.8, 0.0]], roofs[0], 18)
    kit.box(Vector3(0, 1.0, 3.05), Vector3(1.5, 2.4, 0.4), Color(0.45, 0.3, 0.2), 0.05)
    _pillar(Vector3(0, 5.0, 0), 2.7, 11.0)
    var sails := MeshInstance3D.new()
    var sail := Kit.new()
    sail.ball(Vector3.ZERO, Vector3(0.45, 0.45, 0.5), Color(0.45, 0.3, 0.2), 12, 8)
    for i in 4:
        sail.xf = Transform3D(Basis(Vector3.BACK, i * PI / 2.0), Vector3.ZERO)
        sail.box(Vector3(0, 3.0, 0), Vector3(0.2, 6.0, 0.16), Color(0.45, 0.3, 0.2))
        sail.box(Vector3(0.65, 3.5, 0.02), Vector3(1.2, 4.6, 0.05), Color(0.98, 0.95, 0.88))
        for j in 5:
            sail.box(Vector3(0.65, 1.5 + j, 0.05), Vector3(1.25, 0.1, 0.08), Color(0.8, 0.35, 0.28))
    sails.mesh = sail.commit()
    sails.position = _at * Vector3(0, 9.0, 2.75)
    sails.rotation.y = PI
    sails.name = "Ailes"
    add_child(sails)
    # Puits, champs, clôtures, cerisiers
    place(VILLAGE.x, ground(VILLAGE.x, VILLAGE.y), VILLAGE.y)
    kit = _kit()
    kit.lathe(Vector3.ZERO, Vector3.UP, [[0, 1.4], [0.95, 1.4], [0.95, 1.05], [0.2, 1.05], [0.2, 0.0]], Color(0.62, 0.6, 0.62), 16)
    _pillar(Vector3(0, 0.45, 0), 1.4, 0.9)
    for s: float in [-1.0, 1.0]:
        kit.box(Vector3(s * 1.2, 1.5, 0), Vector3(0.18, 2.2, 0.18), Color(0.45, 0.3, 0.2))
        kit.xf = _at * Transform3D(Basis(Vector3.RIGHT, s * 0.7), Vector3(0, 2.75, s * 0.55))
        kit.box(Vector3.ZERO, Vector3(3.0, 0.14, 1.5), roofs[1])
        kit.xf = _at
    _chest(Vector3(0, 0.05, -2.6))
    for r in 5:
        for c in 9:
            var x := VILLAGE.x - 5.5 + c * 1.3
            var z := VILLAGE.y - 8.5 + r * 1.2
            prop("tournesol" if r % 2 else "fleurs", x, ground(x, z), z, c * 1.1, 1.0)
    for i in 22:
        var a := i * TAU / 22.0
        var p := VILLAGE + Vector2.from_angle(a) * 26.5
        if _road(p) > 4.0:
            prop("cloture", p.x, ground(p.x, p.y), p.y, -a + PI / 2.0)
    for i in 13:
        var p := VILLAGE + Vector2.from_angle(i * 0.49 + 0.2) * (23.5 if i % 2 else 29.5)
        if _road(p) > 4.0:
            prop("cerisier" if i % 3 else "rond", p.x, ground(p.x, p.y) - 0.1, p.y, i, _rng.randf_range(0.9, 1.25))
    car(VILLAGE.x + 7.0, VILLAGE.y + 4.0, 0.8, 3)
    _pad(VILLAGE.x - 7.0, ground(VILLAGE.x - 7.0, VILLAGE.y + 13.0) + 0.15, VILLAGE.y + 13.0)


func _ruins() -> void:
    var stone := Color(0.8, 0.76, 0.66)
    var moss := Color(0.5, 0.62, 0.38)
    place(RUINS.x, ground(RUINS.x, RUINS.y), RUINS.y, 0.35)
    # Temple sur gradins
    for k in 4:
        block(Vector3(0, 0.2 + k * 0.45, 0), Vector3(20.0 - k * 1.7, 0.5, 15.0 - k * 1.7), stone.darkened(0.05 * (k % 2)), true, 0.06)
    var y := 1.8
    for ix in 5:
        for iz in 2:
            var broken := (ix == 3 and iz == 0) or (ix == 1 and iz == 1)
            _column(Vector3(-6.4 + ix * 3.2, y, -3.6 + iz * 7.2), 2.3 if broken else 6.0, stone)
    block(Vector3(-3.2, y + 6.3, -3.6), Vector3(8.2, 0.8, 1.6), stone, true, 0.08)
    block(Vector3(3.4, y + 6.3, 3.6), Vector3(8.0, 0.8, 1.6), stone, true, 0.08)
    block(Vector3(-6.4, y + 6.35, 0), Vector3(1.6, 0.7, 8.6), moss, true, 0.08)
    block(Vector3(0, y + 0.4, 0), Vector3(2.6, 0.8, 2.6), stone.darkened(0.15), true, 0.1)
    _kit().loft([[Vector3(0, y + 1.1, 0), 0.02, 0.02, Color(0.7, 0.4, 1)], [Vector3(0, y + 2.3, 0), 0.62, 0.62, Color(0.75, 0.45, 1)], [Vector3(0, y + 4.2, 0), 0.02, 0.02, Color(1, 0.8, 1)]], 6, Vector3.RIGHT, Vector3.BACK, Kit.GLOW)
    _chest(Vector3(2.6, y, 0), PI / 2.0)
    _chest(Vector3(-2.6, y, 0), -PI / 2.0)
    _loot(Vector3(0, y, 2.6))
    # Cercle de pierres, murs effondrés
    for i in 9:
        var a := i * TAU / 9.0
        var p := RUINS + Vector2.from_angle(a) * 19.0
        place(p.x, ground(p.x, p.y) - 0.3, p.y, -a)
        var h := 2.0 + absf(sin(i * 2.4)) * 3.4
        block(Vector3(0, h / 2.0, 0), Vector3(1.1, h, 2.2), stone.lerp(moss, 0.3 * (i % 3)), true, 0.14)
        block(Vector3(0.58, h * 0.6, 0), Vector3(0.05, 0.8, 0.5), Color(0.7, 0.4, 1), false, 0.0, Kit.GLOW)
        if i % 2 == 0:
            _loot(Vector3(-2.0, 0.3, 0))
    for q: Array in [[-13.0, -13.0, 0.4], [14.0, 11.0, 1.4], [12.0, -14.0, 2.2]]:
        var x: float = RUINS.x + q[0]
        var z: float = RUINS.y + q[1]
        place(x, ground(x, z), z, q[2])
        for k in 5:
            block(Vector3(-3.2 + k * 1.6, 1.1 - absf(k - 1.5) * 0.25, 0), Vector3(1.55, 2.6 - absf(k - 1.5) * 0.7, 0.8), stone.lerp(moss, k * 0.12), true, 0.08)
    for i in 14:
        var p := _in_disc(RUINS, 24.0)
        if p.distance_to(RUINS) > 13.0:
            prop(["rocher", "buisson", "rond", "cristal"][i % 4], p.x, ground(p.x, p.y) - 0.1, p.y, i * 1.9, _rng.randf_range(0.7, 1.2))
    _pad(RUINS.x + 15.0, ground(RUINS.x + 15.0, RUINS.y) + 0.15, RUINS.y)


func _column(pos: Vector3, height: float, color: Color) -> void:
    var kit := _kit()
    kit.box(pos + Vector3(0, 0.2, 0), Vector3(1.5, 0.4, 1.5), color.darkened(0.08), 0.06)
    kit.lathe(pos + Vector3(0, 0.4, 0), Vector3.UP, [[0, 0.62], [0.2, 0.56], [height - 0.8, 0.46], [height - 0.7, 0.62], [height - 0.5, 0.62], [height - 0.5, 0.0]], color, 12)
    if height > 4.0:
        kit.box(pos + Vector3(0, height - 0.1, 0), Vector3(1.5, 0.35, 1.5), color.darkened(0.08), 0.06)
    _pillar(pos + Vector3(0, height / 2.0, 0), 0.6, height)


# Îlots volants autour de l'île, accessibles au grappin ou en planeur.
func _islets() -> void:
    var list := [[-36.0, 16.0, 17.0, 6.5], [30.0, 26.0, 21.0, 7.0], [-40.0, -30.0, 25.0, 5.5], [50.0, -118.0, 24.0, 6.5], [-92.0, 88.0, 20.0, 6.5], [38.0, -34.0, 27.0, 5.0], [-52.0, -128.0, 19.0, 6.0], [118.0, 100.0, 22.0, 7.0], [8.0, 108.0, 18.0, 6.0], [150.0, -96.0, 23.0, 6.5], [-160.0, -60.0, 21.0, 7.0], [112.0, -6.0, 19.0, 6.0]]
    for i in list.size():
        var q: Array = list[i]
        var r: float = q[3]
        place(q[0], q[2], q[1], i * 1.3)
        var kit := _kit()
        var grass := Color(0.45, 0.74, 0.32) if i % 2 == 0 else Color(0.95, 0.62, 0.78)
        kit.loft([
            [Vector3(0, -r * 1.35, 0), 0.05, 0.05, Color(0.35, 0.3, 0.45)], [Vector3(0.4, -r * 0.95, 0.2), r * 0.3, r * 0.26, Color(0.4, 0.34, 0.42)],
            [Vector3(0.2, -r * 0.5, 0), r * 0.62, r * 0.58, Color(0.5, 0.42, 0.42)], [Vector3(0, -0.8, 0), r * 0.94, r * 0.92, Color(0.55, 0.46, 0.42)],
            [Vector3(0, -0.2, 0), r, r, grass.darkened(0.15)], [Vector3(0, 0, 0), r * 0.94, r * 0.94, grass], [Vector3(0, 0.02, 0), r * 0.4, r * 0.4, grass.lightened(0.08)],
        ], 18)
        _pillar(Vector3(0, -0.65, 0), r * 0.95, 1.3)
        _pillar(Vector3(0, -r * 0.55, 0), r * 0.55, r * 0.7)
        kit.ball(Vector3(0, -r * 1.4, 0), Vector3(0.35, 0.8, 0.35), CYAN, 6, 4, Kit.GLOW)
        _chest(Vector3(0, 0.02, 0), 0.5)
        loot_spots.append(Vector3(q[0] + r * 0.52, q[2] + 0.02, q[1] + r * 0.38))
        var a: float = q[1] * 0.7
        var foot := Vector2(q[0] + cos(a) * (r + 1.7), q[1] + sin(a) * (r + 1.7))
        var low := ground(foot.x, foot.y)
        place(foot.x, low + 0.1, foot.y)
        _lift(Vector3.ZERO, q[2] - low + 2.4)
        prop("cerisier" if i % 2 else "rond", q[0] - r * 0.45, q[2] - 0.1, q[1] + r * 0.3, i, 1.0)
        prop("cristal", q[0] + r * 0.4, q[2], q[1] - r * 0.5, i, 1.1)
    for q: Vector2 in [Vector2(-34, 2), Vector2(38, 6), Vector2(20, -100), Vector2(-100, -20), Vector2(130, -10), Vector2(10, 70), Vector2(-120, 70), Vector2(150, 110)]:
        _pad(q.x, ground(q.x, q.y) + 0.15, q.y)


func _roadside() -> void:
    for i in 520:
        var a := _rng.randf() * TAU
        var p := Vector2.from_angle(a) * sqrt(_rng.randf_range(0.01, 0.92)) * 224.0
        var free := _road(p) > 4.5
        for key: String in PLACES:
            if p.distance_to(PLACES[key][0]) < PLACES[key][1] + 3.0:
                free = false
        for pad in jump_pads:
            if p.distance_to(Vector2(pad.x, pad.z)) < 5.0:
                free = false
        for lift in lifts:
            if p.distance_to(Vector2(lift["pos"].x, lift["pos"].z)) < 4.0:
                free = false
        if not free:
            continue
        var kind: String = ["rond", "pin", "buisson", "rocher", "cerisier", "rond", "buisson", "fleurs"][i % 8]
        prop(kind, p.x, ground(p.x, p.y) - 0.1, p.y, i, _rng.randf_range(0.8, 1.3))
        if i % 13 == 0:
            place(p.x + 2.2, ground(p.x + 2.2, p.y), p.y)
            _loot(Vector3.ZERO)
    var grass := 700 if _light else 3600
    for i in grass:
        var p := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 224.0
        if _road(p) > 3.2 and p.distance_to(CITY) > 37.0 and p.distance_to(DESERT) > 38.0 and p.distance_to(LAKE) > 27.0 and p.length() > 19.0 and p.distance_to(PEAK) > 30.0 and p.distance_to(ARENA) > 29.0 and p.distance_to(HARBOR) > 38.0 and p.distance_to(VOLCANO) > 36.0:
            prop("herbe" if i % 9 else "fleurs", p.x, ground(p.x, p.y) - 0.02, p.y, i, _rng.randf_range(0.7, 1.4))
    for name_place: Vector2 in [CITY, FOREST, DESERT, VILLAGE, RUINS, ARENA, PARK, HARBOR, SWAMP]:
        var p := name_place * 0.5 + name_place.normalized().orthogonal() * 6.0
        prop("lampadaire", p.x, ground(p.x, p.y), p.y, p.angle())


func _in_disc(center: Vector2, radius: float) -> Vector2:
    return (center + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * radius).limit_length(RADIUS - 9.0)


# Point au hasard sur une pente douce : le butin reste atteignable à pied.
func _calm(center: Vector2, radius: float) -> Vector2:
    var p := _in_disc(center, radius)
    for i in 40:
        var h := ground(p.x, p.y)
        var rise := maxf(absf(ground(p.x + 1.5, p.y) - ground(p.x - 1.5, p.y)), absf(ground(p.x, p.y + 1.5) - ground(p.x, p.y - 1.5)))
        var free := p.distance_to(PEAK) > 36.0 or _trail(p).x < 1.6 or _trail(p).x > 7.5
        for home in _homes:
            free = free and p.distance_to(Vector2(home.x, home.y)) > home.z
        if free and rise < 1.7 and h > -1.5:
            break
        p = _in_disc(center, radius)
    return p


func _scatter(center: Vector2, radius: float, count: int, gap: float, hole: float) -> Array[Vector2]:
    var found: Array[Vector2] = []
    for i in count * 3:
        var p := _in_disc(center, radius)
        var ok := p.distance_to(center) >= hole and _road(p) > 3.2
        for q in found:
            if q.distance_to(p) < gap:
                ok = false
                break
        if ok:
            found.append(p)
        if found.size() >= count:
            break
    return found


# ---------- Décors répétés (affichés par lots) ----------

func prop(kind: String, x: float, y: float, z: float, angle := 0.0, size := 1.0) -> void:
    var key := "%s|%d|%d" % [kind, floori(x / 60.0), floori(z / 60.0)]
    if not _props.has(key):
        _props[key] = []
    _props[key].append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * size), Vector3(x, y, z)))
    if kind == "cristal":
        crystals.append(Vector3(x, y, z))
    var trunk: Array = {"pin": [0.3, 5.0], "sapin_neige": [0.3, 5.0], "rond": [0.32, 4.0], "geant": [1.1, 14.0], "cerisier": [0.3, 3.6], "palmier": [0.25, 5.0], "cactus": [0.4, 3.0], "rocher": [0.9, 1.2], "rocher_rouge": [0.9, 1.2], "roche_noire": [0.9, 1.2], "cristal": [0.6, 2.4], "lampadaire": [0.15, 5.0], "parasol": [0.1, 2.6], "banc": [0.5, 0.5]}.get(kind, [])
    if trunk.size() > 0:
        _trunks.append(Vector4(x, y, z, trunk[0] * size))
        place(x, y, z, angle)
        _pillar(Vector3(0, trunk[1] * size / 2.0, 0), trunk[0] * size, trunk[1] * size)
    if kind in ["rond", "geant", "cerisier"]:
        # Feuillage solide pour s'y accrocher au grappin et s'y percher
        var shape := CollisionShape3D.new()
        var form := SphereShape3D.new()
        form.radius = (3.6 if kind == "geant" else 1.75) * size
        shape.shape = form
        shape.position = Vector3(x, y + (16.0 if kind == "geant" else 4.9) * size, z)
        _body.add_child(shape)


func _prop_mesh(kind: String) -> ArrayMesh:
    var kit := Kit.new()
    var bark := Color(0.45, 0.3, 0.2)
    match kind:
        "pin", "sapin_neige":
            kit.tube([Vector3(0, -0.4, 0), Vector3(0, 2.0, 0), Vector3(0.05, 5.5, 0)], [0.32, 0.24, 0.08], bark, 8)
            var snowy := kind == "sapin_neige"
            for k in 4:
                var y := 1.4 + k * 1.25
                var r := 2.0 - k * 0.43
                var green := Color(0.1, 0.42, 0.3).lightened(k * 0.05)
                var rings := [[Vector3(0, y + 0.18, 0), r * 0.35, r * 0.35, green.darkened(0.4)], [Vector3(0, y - 0.12, 0), r, r, green.darkened(0.15)], [Vector3(0, y + 0.5, 0), r * 0.66, r * 0.66, green], [Vector3(0, y + 1.3, 0), r * 0.28, r * 0.28, green.lightened(0.08)], [Vector3(0, y + 1.95, 0), 0.03, 0.03, green.lightened(0.15)]]
                if snowy:
                    for j in range(2, 5):
                        rings[j][3] = Color(0.93, 0.97, 1.0)
                kit.loft(rings, 11)
        "rond", "cerisier", "geant":
            var s := 3.3 if kind == "geant" else 1.0
            var leaf := Color(0.26, 0.6, 0.24) if kind == "rond" else Color(1.0, 0.6, 0.76)
            if kind == "geant":
                leaf = Color(0.16, 0.47, 0.33)
            kit.tube([Vector3(0, -0.4, 0), Vector3(0.05 * s, 1.4 * s, 0), Vector3(-0.05 * s, 2.8 * s, 0.05), Vector3(0, 4.2 * s, 0)], [0.42 * s, 0.27 * s, 0.22 * s, 0.1 * s], bark, 9)
            for k in 4:
                var a := k * 1.7
                var root := Vector3(cos(a), 0, sin(a)) * 0.3 * s
                kit.tube([root + Vector3(0, 0.6 * s, 0) * 0.6, root * 2.4 + Vector3(0, -0.15, 0)], [0.14 * s, 0.05 * s], bark.darkened(0.1), 6)
                kit.tube([Vector3(0, 2.4 * s, 0), Vector3(cos(a) * 1.0 * s, 3.5 * s, sin(a) * 1.0 * s)], [0.12 * s, 0.06 * s], bark, 6)
            var puffs := [[0.0, 5.3, 0.0, 1.55], [1.15, 4.5, 0.2, 1.2], [-1.05, 4.6, 0.5, 1.25], [0.2, 4.4, -1.15, 1.2], [0.1, 4.3, 1.2, 1.1], [-0.5, 5.6, -0.5, 1.05]]
            if kind == "geant":
                puffs = [[0.0, 5.3, 0.0, 1.25], [1.25, 4.6, 0.2, 0.95], [-1.2, 4.75, 0.5, 1.0], [0.2, 4.5, -1.3, 0.95], [0.1, 4.4, 1.3, 0.9], [-0.5, 5.7, -0.5, 0.85]]
            for k in puffs.size():
                var q: Array = puffs[k]
                kit.ball(Vector3(q[0], q[1], q[2]) * s, Vector3(q[3], q[3] * 0.82, q[3]) * s, leaf.lightened(0.05 * (k % 3)).darkened(0.08 * float(k in [3, 4])), 11, 8)
        "palmier":
            kit.tube([Vector3(0, -0.4, 0), Vector3(0.2, 1.6, 0), Vector3(0.55, 3.4, 0), Vector3(1.1, 5.0, 0)], [0.3, 0.22, 0.19, 0.17], Color(0.68, 0.52, 0.34), 9)
            for k in 9:
                var a := k * TAU / 9.0
                var d := Vector3(cos(a), 0, sin(a))
                kit.tube([Vector3(1.1, 5.0, 0), Vector3(1.1, 5.6, 0) + d * 1.0, Vector3(1.1, 5.3, 0) + d * 2.0, Vector3(1.1, 4.3, 0) + d * 2.8], [0.08, 0.36, 0.33, 0.02], Color(0.2, 0.6, 0.28), 6, Kit.MATTE, 0.16, Color(0.55, 0.78, 0.3))
            for k in 3:
                kit.ball(Vector3(1.1 + cos(k * 2.1) * 0.25, 4.85, sin(k * 2.1) * 0.25), Vector3.ONE * 0.17, Color(0.42, 0.26, 0.15), 8, 6)
        "cactus":
            var green := Color(0.3, 0.6, 0.32)
            kit.tube([Vector3(0, -0.3, 0), Vector3(0, 1.6, 0), Vector3(0, 2.9, 0), Vector3(0, 3.2, 0)], [0.38, 0.42, 0.36, 0.12], green, 9)
            kit.tube([Vector3(0.2, 1.2, 0), Vector3(1.0, 1.3, 0), Vector3(1.1, 1.8, 0), Vector3(1.1, 2.5, 0), Vector3(1.1, 2.65, 0)], [0.24, 0.24, 0.25, 0.22, 0.08], green.lightened(0.06), 8)
            kit.tube([Vector3(-0.2, 1.7, 0), Vector3(-0.85, 1.8, 0), Vector3(-0.92, 2.2, 0), Vector3(-0.92, 2.7, 0), Vector3(-0.92, 2.85, 0)], [0.2, 0.2, 0.21, 0.18, 0.06], green, 8)
            kit.ball(Vector3(0, 3.25, 0), Vector3(0.18, 0.13, 0.18), Color(1, 0.4, 0.6), 8, 6)
        "rocher", "rocher_rouge", "roche_noire":
            var c := {"rocher": Color(0.55, 0.55, 0.6), "rocher_rouge": Color(0.8, 0.42, 0.27), "roche_noire": Color(0.24, 0.2, 0.26)}[kind] as Color
            kit.loft([[Vector3(0, -0.3, 0), 0.9, 0.75, c.darkened(0.2)], [Vector3(0.05, 0.3, 0), 1.05, 0.85, c], [Vector3(0.1, 0.85, 0.05), 0.8, 0.62, c.lightened(0.08)], [Vector3(0.15, 1.15, 0), 0.4, 0.32, c.lightened(0.16)]], 7)
            kit.loft([[Vector3(0.9, -0.3, 0.5), 0.5, 0.45, c.darkened(0.2)], [Vector3(0.9, 0.25, 0.5), 0.45, 0.4, c], [Vector3(0.92, 0.5, 0.5), 0.2, 0.18, c.lightened(0.1)]], 6)
        "cristal":
            for k in 5:
                var a := k * 1.3
                var d := Vector3(cos(a) * 0.35, 0, sin(a) * 0.35) * (0.0 if k == 0 else 1.0)
                var tall := 2.5 - k * 0.32
                var tint := Color(0.45, 0.85, 1.0).lerp(Color(0.75, 0.5, 1.0), k / 4.0)
                kit.loft([[d, 0.2, 0.2, tint.darkened(0.3)], [d * 2.0 + Vector3(0, tall * 0.7, 0), 0.28, 0.28, tint], [d * 2.6 + Vector3(0, tall, 0), 0.01, 0.01, Color.WHITE]], 6, Vector3.RIGHT, Vector3.BACK, Kit.GLOW if k % 2 == 0 else Kit.METAL)
        "buisson":
            for q: Array in [[0.0, 0.45, 0.0, 0.7], [0.6, 0.35, 0.2, 0.5], [-0.55, 0.35, -0.1, 0.52], [0.1, 0.35, -0.5, 0.48]]:
                kit.ball(Vector3(q[0], q[1], q[2]), Vector3(q[3], q[3] * 0.8, q[3]), Color(0.24, 0.55, 0.26).lightened(q[3] * 0.1), 9, 6)
        "fougere":
            for k in 7:
                var a := k * TAU / 7.0
                var d := Vector3(cos(a), 0, sin(a))
                kit.tube([Vector3.ZERO, d * 0.4 + Vector3(0, 0.55, 0), d * 0.9 + Vector3(0, 0.45, 0)], [0.04, 0.16, 0.01], Color(0.2, 0.52, 0.28), 5, Kit.MATTE, 0.2, Color(0.5, 0.78, 0.4))
        "champignon":
            var cap := Color(0.35, 0.9, 1.0)
            kit.tube([Vector3(0, -0.1, 0), Vector3(0.04, 0.5, 0), Vector3(0, 1.0, 0)], [0.17, 0.12, 0.14], Color(0.92, 0.9, 0.82), 8)
            kit.loft([[Vector3(0, 0.92, 0), 0.12, 0.12, Color(0.8, 0.95, 1)], [Vector3(0, 0.88, 0), 0.62, 0.62, cap], [Vector3(0, 1.12, 0), 0.52, 0.52, cap.darkened(0.15)], [Vector3(0, 1.32, 0), 0.22, 0.22, cap.darkened(0.25)]], 12, Vector3.RIGHT, Vector3.BACK, Kit.GLOW)
            kit.tube([Vector3(0.5, -0.1, 0.2), Vector3(0.52, 0.42, 0.2)], [0.08, 0.07], Color(0.92, 0.9, 0.82), 6)
            kit.ball(Vector3(0.52, 0.45, 0.2), Vector3(0.28, 0.15, 0.28), cap.darkened(0.1), 9, 6, Kit.GLOW)
        "herbe":
            for k in 5:
                var a := k * 1.3
                var d := Vector3(cos(a), 0, sin(a))
                kit.tube([d * 0.08, d * 0.16 + Vector3(0, 0.3, 0), d * 0.34 + Vector3(0, 0.52, 0)], [0.045, 0.035, 0.002], Color(0.3, 0.6, 0.25), 3, Kit.MATTE, 0.4, Color(0.62, 0.85, 0.38))
        "fleurs":
            for k in 4:
                var a := k * 1.7
                var p := Vector3(cos(a) * 0.24, 0, sin(a) * 0.24)
                kit.tube([p, p + Vector3(0, 0.38 + k * 0.05, 0)], [0.018, 0.014], Color(0.3, 0.6, 0.28), 3)
                kit.ball(p + Vector3(0, 0.4 + k * 0.05, 0), Vector3(0.1, 0.05, 0.1), [Color(1, 0.5, 0.65), Color(1, 0.9, 0.4), Color(0.75, 0.55, 1), Color(1, 1, 1)][k], 6, 4)
        "tournesol":
            kit.tube([Vector3.ZERO, Vector3(0.03, 0.8, 0), Vector3(0, 1.5, 0)], [0.035, 0.03, 0.03], Color(0.35, 0.6, 0.28), 5)
            kit.lathe(Vector3(0, 1.52, -0.03), Vector3(0, 0.35, 1).normalized(), [[0, 0.0], [0, 0.32], [0.04, 0.14, Color(0.4, 0.24, 0.12)], [0.07, 0.0]], Color(1.0, 0.78, 0.15), 11)
            kit.ball(Vector3(0.14, 0.75, 0), Vector3(0.18, 0.03, 0.09), Color(0.35, 0.62, 0.3), 7, 4)
        "lampadaire":
            kit.lathe(Vector3.ZERO, Vector3.UP, [[0, 0.24], [0.3, 0.2], [0.35, 0.1], [4.6, 0.07]], Color(0.2, 0.24, 0.34), 10, Kit.METAL)
            kit.tube([Vector3(0, 4.5, 0), Vector3(0.2, 5.0, 0), Vector3(1.0, 5.1, 0)], [0.07, 0.07, 0.06], Color(0.2, 0.24, 0.34), 8, Kit.METAL)
            kit.box(Vector3(1.05, 5.02, 0), Vector3(0.9, 0.14, 0.34), Color(0.2, 0.24, 0.34), 0.05, Kit.METAL)
            kit.box(Vector3(1.05, 4.93, 0), Vector3(0.75, 0.06, 0.24), Color(1.0, 0.93, 0.7), 0.0, Kit.GLOW)
        "banc":
            for z: float in [-0.16, 0.04, 0.24]:
                kit.box(Vector3(0, 0.46, z), Vector3(1.9, 0.07, 0.17), Color(0.62, 0.42, 0.26), 0.02)
            for y: float in [0.7, 0.92]:
                kit.box(Vector3(0, y, -0.28), Vector3(1.9, 0.16, 0.06), Color(0.62, 0.42, 0.26), 0.02)
            for x: float in [-0.75, 0.75]:
                kit.box(Vector3(x, 0.22, 0.04), Vector3(0.09, 0.44, 0.5), Color(0.2, 0.22, 0.28), 0.02)
                kit.box(Vector3(x, 0.7, -0.24), Vector3(0.08, 0.6, 0.06), Color(0.2, 0.22, 0.28), 0.02)
        "cloture":
            for x: float in [-1.6, 0.0, 1.6]:
                kit.box(Vector3(x, 0.5, 0), Vector3(0.16, 1.3, 0.16), Color(0.95, 0.95, 0.93), 0.03)
            for y: float in [0.45, 0.85]:
                kit.box(Vector3(0, y, 0), Vector3(3.7, 0.12, 0.08), Color(0.95, 0.95, 0.93), 0.02)
        "parasol":
            kit.tube([Vector3(0, -0.2, 0), Vector3(0.15, 2.5, 0)], [0.05, 0.05], WHITE, 6)
            for k in 8:
                var a0 := k * TAU / 8.0
                var part := kit._parts[Kit.MATTE]
                var c := Color(1.0, 0.42, 0.38) if k % 2 == 0 else WHITE
                var top := Vector3(0.15, 2.75, 0)
                var p0 := Vector3(0.15 + cos(a0) * 1.6, 2.2, sin(a0) * 1.6)
                var p1 := Vector3(0.15 + cos(a0 + TAU / 8.0) * 1.6, 2.2, sin(a0 + TAU / 8.0) * 1.6)
                for s: float in [1.0, -1.0]:
                    var normal := (p1 - top).cross(p0 - top).normalized() * s
                    kit.tri(part, kit.vert(part, top, normal, c), kit.vert(part, p0, normal, c), kit.vert(part, p1, normal, c), normal)
            kit.box(Vector3(1.6, 0.06, 0.4), Vector3(0.9, 0.05, 1.9), Color(0.2, 0.7, 0.8), 0.02)
    return kit.commit(true)


func _flush() -> void:
    for key: Vector2i in _kits:
        var node := MeshInstance3D.new()
        node.mesh = _kits[key].commit()
        add_child(node)
    var meshes := {}
    var small := ["herbe", "fleurs", "fougere", "champignon", "tournesol", "buisson", "banc", "cloture", "parasol"]
    for key: String in _props:
        var kind := key.get_slice("|", 0)
        if not meshes.has(kind):
            meshes[kind] = _prop_mesh(kind)
        var list: Array = _props[key]
        var center := Vector3.ZERO
        for xf: Transform3D in list:
            center += xf.origin / list.size()
        var multi := MultiMesh.new()
        multi.transform_format = MultiMesh.TRANSFORM_3D
        multi.mesh = meshes[kind]
        multi.instance_count = list.size()
        for i in list.size():
            var xf: Transform3D = list[i]
            xf.origin -= center
            multi.set_instance_transform(i, xf)
        var node := MultiMeshInstance3D.new()
        node.multimesh = multi
        node.position = center
        if kind in small:
            node.visibility_range_end = 85.0 if _light else 125.0
            node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(node)
    _kits.clear()
    _props.clear()


func _process(delta: float) -> void:
    var sails := get_node_or_null("Ailes")
    if sails:
        sails.rotate_object_local(Vector3.BACK, delta * 0.5)
    var wheel := get_node_or_null("Roue")
    if wheel:
        wheel.rotate_object_local(Vector3.BACK, delta * 0.16)
        for cabin: Node3D in wheel.get_children():
            cabin.rotation.z -= delta * 0.16


func place_name(pos: Vector3) -> String:
    for key: String in PLACES:
        if Vector2(pos.x, pos.z).distance_to(PLACES[key][0]) < PLACES[key][1]:
            return key
    return ""


func soil(_pos: Vector3) -> Dictionary:
    return {"speed": 1.0, "grip": 1.0, "gravity": 1.0, "jump": 1.0, "dust": Color(0.6, 0.5, 0.4)}
