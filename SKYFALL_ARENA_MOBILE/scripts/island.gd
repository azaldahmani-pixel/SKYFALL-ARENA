extends Node3D
# L'île flottante : ville, forêt, ruines, tour centrale et plateformes.

const Model := preload("res://scripts/model.gd")
const RADIUS := 90.0
const CITY := Vector2(48, -22)
const FOREST := Vector2(-46, -28)
const RUINS := Vector2(-32, 46)
const PADS := Vector2(36, 46)

var loot_spots: Array[Vector3] = []
var jump_pads: Array[Vector3] = []

var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _body := StaticBody3D.new()
var _batches := {}
var _materials := {}


func build() -> void:
    _rng.seed = 7
    _noise.seed = 7
    _noise.frequency = 0.02
    add_child(_body)
    _materials = {
        "beton": Model.material(Color(0.24, 0.32, 0.46)),
        "sombre": Model.material(Color(0.12, 0.17, 0.29)),
        "neon": Model.material(Color(0.15, 0.85, 1.0), 1.3),
        "violet": Model.material(Color(0.6, 0.3, 1.0), 1.2),
        "pierre": Model.material(Color(0.62, 0.6, 0.55)),
        "tronc": Model.material(Color(0.34, 0.23, 0.2)),
        "feuille": Model.material(Color(0.08, 0.5, 0.46)),
        "feuille2": Model.material(Color(0.12, 0.62, 0.5)),
    }
    _terrain()
    _city()
    _forest()
    _ruins()
    _tower()
    _platforms()
    for i in 14:
        var a := _rng.randf() * TAU
        var d := _rng.randf_range(18.0, 76.0)
        _loot(cos(a) * d, sin(a) * d)
    _flush()


func edge(angle: float) -> float:
    return RADIUS + sin(angle * 3.0) * 4.0 + sin(angle * 7.0 + 1.0) * 2.5


func ground(x: float, z: float) -> float:
    var p := Vector2(x, z)
    var flat := smoothstep(14.0, 28.0, p.length())
    flat *= smoothstep(27.0, 40.0, p.distance_to(CITY))
    flat *= smoothstep(20.0, 32.0, p.distance_to(RUINS))
    flat *= smoothstep(16.0, 26.0, p.distance_to(PADS))
    return _noise.get_noise_2d(x, z) * 9.0 * flat


func _terrain() -> void:
    var top := SurfaceTool.new()
    top.begin(Mesh.PRIMITIVE_TRIANGLES)
    top.set_smooth_group(-1)
    var rings := 32
    var segments := 72
    for r in rings:
        for s in segments:
            var a := _top_point(r, s, rings, segments)
            var b := _top_point(r + 1, s, rings, segments)
            var c := _top_point(r + 1, s + 1, rings, segments)
            var d := _top_point(r, s + 1, rings, segments)
            _triangle(top, a, b, c)
            if r > 0:
                _triangle(top, a, c, d)
    # Roche sous l'île
    var levels := [[1.0, 0.0], [0.93, -7.0], [0.66, -20.0], [0.36, -36.0], [0.0, -56.0]]
    for i in levels.size() - 1:
        for s in segments:
            var a := _rock_point(levels[i], i, s, segments)
            var b := _rock_point(levels[i + 1], i + 1, s, segments)
            var c := _rock_point(levels[i + 1], i + 1, s + 1, segments)
            var d := _rock_point(levels[i], i, s + 1, segments)
            for v: Vector3 in [a, b, c, a, c, d]:
                top.set_color(Color(0.3, 0.27, 0.4))
                top.add_vertex(v)
    top.generate_normals()
    var node := MeshInstance3D.new()
    node.mesh = top.commit()
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat.roughness = 1.0
    node.material_override = mat
    add_child(node)
    var shape := CollisionShape3D.new()
    var trimesh := node.mesh.create_trimesh_shape()
    trimesh.backface_collision = true
    shape.shape = trimesh
    _body.add_child(shape)


func _top_point(r: int, s: int, rings: int, segments: int) -> Vector3:
    var a := float(s % segments) / segments * TAU
    var d := edge(a) * r / rings
    var x := cos(a) * d
    var z := sin(a) * d
    return Vector3(x, ground(x, z), z)


func _rock_point(level: Array, i: int, s: int, segments: int) -> Vector3:
    var a := float(s % segments) / segments * TAU
    var ratio: float = level[0]
    var y: float = level[1]
    var d := edge(a) * ratio
    if i == 0:
        return Vector3(cos(a) * d, ground(cos(a) * d, sin(a) * d), sin(a) * d)
    d *= 1.0 + sin(a * 9.0 + i) * 0.07
    return Vector3(cos(a) * d, y + sin(a * 11.0) * 1.5, sin(a) * d)


func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
    var mid := (a + b + c) / 3.0
    var p := Vector2(mid.x, mid.z)
    var color := Color(0.16, 0.52, 0.47)
    if p.distance_to(CITY) < 30.0:
        color = Color(0.2, 0.26, 0.36)
    elif p.distance_to(RUINS) < 23.0:
        color = Color(0.55, 0.52, 0.42)
    elif p.distance_to(FOREST) < 34.0:
        color = Color(0.09, 0.37, 0.37)
    elif p.length() < 14.0 or p.distance_to(PADS) < 15.0:
        color = Color(0.22, 0.32, 0.47)
    color = color.lightened(clampf(mid.y * 0.04, 0.0, 0.2))
    for v: Vector3 in [a, b, c]:
        st.set_color(color)
        st.add_vertex(v)


func _city() -> void:
    for ix in range(-1, 2):
        for iz in range(-1, 2):
            var x := CITY.x + ix * 17.0
            var z := CITY.y + iz * 17.0
            if (ix + iz) % 2 == 0:
                var h := _rng.randf_range(9.0, 20.0)
                box(Vector3(x, h / 2.0 - 0.5, z), Vector3(9, h + 1.0, 9), "beton")
                for k in int(h / 3.5):
                    box(Vector3(x, 2.5 + k * 3.5, z), Vector3(9.1, 0.25, 9.1), "neon" if k % 2 == 0 else "violet", false)
                box(Vector3(x, h + 0.4, z - 4.3), Vector3(9, 0.8, 0.4), "sombre")
            else:
                _house(x, z, 9.0, 9.0, 4.2, "beton")


func _house(x: float, z: float, w: float, d: float, h: float, mat: String) -> void:
    box(Vector3(x, h / 2.0, z - d / 2.0), Vector3(w, h, 0.4), mat)
    box(Vector3(x - w / 2.0, h / 2.0, z), Vector3(0.4, h, d), mat)
    box(Vector3(x + w / 2.0, h / 2.0, z), Vector3(0.4, h, d), mat)
    var side := (w - 3.0) / 2.0
    for s: float in [-1.0, 1.0]:
        box(Vector3(x + s * (1.5 + side / 2.0), h / 2.0, z + d / 2.0), Vector3(side, h, 0.4), mat)
    box(Vector3(x, h, z), Vector3(w + 0.8, 0.4, d + 0.8), "sombre")
    box(Vector3(x, h - 0.7, z + d / 2.0 + 0.25), Vector3(3, 0.2, 0.1), "neon", false)
    _loot(x - 2.0, z - 1.5)
    _loot(x + 2.0, z - 1.5)


func _forest() -> void:
    var placed: Array[Vector2] = []
    for i in 160:
        var p := FOREST + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 33.0
        var free := p.length() < 80.0 and p.length() > 16.0
        for q in placed:
            if q.distance_to(p) < 4.0:
                free = false
        if not free or placed.size() >= 60:
            continue
        placed.append(p)
        var y := ground(p.x, p.y)
        var s := _rng.randf_range(0.8, 1.5)
        box(Vector3(p.x, y + 1.6 * s, p.y), Vector3(0.6, 3.8 * s, 0.6) , "tronc")
        var leaf := "feuille" if i % 2 == 0 else "feuille2"
        for k in 3:
            var size := (3.8 - k * 1.05) * s
            _add(leaf, Vector3(p.x, y + (3.2 + k * 1.35) * s, p.y), Vector3(size, 1.5 * s, size), i + k * 0.5)
    for i in 7:
        var p := FOREST + Vector2.from_angle(i * 0.9) * _rng.randf_range(4.0, 26.0)
        _loot(p.x, p.y)


func _ruins() -> void:
    for i in 12:
        var a := i / 12.0 * TAU
        var h := _rng.randf_range(2.0, 7.0)
        var p := RUINS + Vector2.from_angle(a) * 15.0
        box(Vector3(p.x, h / 2.0 - 0.2, p.y), Vector3(1.6, h, 1.6), "pierre")
    for i in 7:
        var p := RUINS + Vector2.from_angle(i * 0.9 + 0.3) * 9.0
        var h := _rng.randf_range(1.2, 3.4)
        box(Vector3(p.x, h / 2.0 - 0.2, p.y), Vector3(5, h, 0.9), "pierre", true, i * 0.8)
    box(Vector3(RUINS.x, 0.4, RUINS.y), Vector3(6, 0.8, 6), "pierre")
    box(Vector3(RUINS.x, 2.0, RUINS.y), Vector3(0.7, 2.6, 0.7), "violet")
    for i in 6:
        var p := RUINS + Vector2.from_angle(i * 1.05) * 6.0
        _loot(p.x, p.y)


func _tower() -> void:
    var height := 24.0
    box(Vector3(0, height / 2.0, 0), Vector3(6, height, 6), "sombre")
    for k in 6:
        box(Vector3(0, 3.0 + k * 4.0, 0), Vector3(6.15, 0.3, 6.15), "neon", false)
    # Escalier en spirale jusqu'au sommet
    for i in 20:
        var a := i * 0.6
        box(Vector3(cos(a) * 6.1, 0.8 + i * 1.18, sin(a) * 6.1), Vector3(3, 0.4, 3), "beton", true, -a)
    box(Vector3(0, height + 7.0, 0), Vector3(0.8, 14, 0.8), "neon")
    for p: Vector2 in [Vector2(2, 2), Vector2(-2, -2), Vector2(2, -2)]:
        loot_spots.append(Vector3(p.x, height, p.y))


func _platforms() -> void:
    var heights := [0.0, 6.5, 12.0, 17.5]
    for i in 4:
        var a := i * 1.7
        var p := PADS + Vector2.from_angle(a) * (0.0 if i == 0 else 8.0)
        var y: float = heights[i]
        if i > 0:
            box(Vector3(p.x, y - 0.4, p.y), Vector3(7, 0.8, 7), "beton")
            box(Vector3(p.x, y - 0.9, p.y), Vector3(5, 0.3, 5), "neon", false)
            loot_spots.append(Vector3(p.x + 2.0, y, p.y + 2.0))
        if i < 3:
            _pad(Vector3(p.x, y, p.y))
    # Tremplins près de la ville, des ruines et de la forêt
    for p: Vector2 in [CITY + Vector2(8.5, 8.5), CITY + Vector2(-8.5, -8.5), RUINS + Vector2(0, 19), FOREST + Vector2(28, 22)]:
        _pad(Vector3(p.x, ground(p.x, p.y), p.y))


func _pad(pos: Vector3) -> void:
    jump_pads.append(pos)
    box(pos + Vector3(0, 0.05, 0), Vector3(2.6, 0.2, 2.6), "violet", false)
    box(pos + Vector3(0, 0.1, 0), Vector3(1.5, 0.2, 1.5), "neon", false)


func _loot(x: float, z: float) -> void:
    loot_spots.append(Vector3(x, ground(x, z), z))


func box(pos: Vector3, size: Vector3, mat: String, solid := true, angle := 0.0) -> void:
    _add(mat, pos, size, angle)
    if solid:
        var shape := CollisionShape3D.new()
        var form := BoxShape3D.new()
        form.size = size
        shape.shape = form
        shape.position = pos
        shape.rotation.y = angle
        _body.add_child(shape)


func _add(mat: String, pos: Vector3, size: Vector3, angle: float) -> void:
    if not _batches.has(mat):
        _batches[mat] = []
    _batches[mat].append(Transform3D(Basis(Vector3.UP, angle) * Basis.from_scale(size), pos))


# Un seul affichage groupé par matériau : essentiel pour les petits téléphones.
func _flush() -> void:
    for key: String in _batches:
        var list: Array = _batches[key]
        var multi := MultiMesh.new()
        multi.transform_format = MultiMesh.TRANSFORM_3D
        multi.mesh = BoxMesh.new()
        multi.instance_count = list.size()
        for i in list.size():
            multi.set_instance_transform(i, list[i])
        var node := MultiMeshInstance3D.new()
        node.multimesh = multi
        node.material_override = _materials[key]
        add_child(node)
