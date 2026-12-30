extends Node3D
# Capsule céleste : coffre orné, colonne de lumière, ouverture animée.

const Kit := preload("res://scripts/kit.gd")
const DELAY := 0.42           # temps entre l'action et la sortie du butin

static var _meshes := {}
static var _beam_mat: ShaderMaterial

var _lid := Node3D.new()
var _body := Node3D.new()
var _beam := MeshInstance3D.new()


func _ready() -> void:
    if _meshes.is_empty():
        _make()
    add_child(_body)
    _part("base", _body)
    _lid.position = Vector3(0, 0.56, -0.36)
    _body.add_child(_lid)
    _part("couvercle", _lid)
    var tube := CylinderMesh.new()
    tube.top_radius = 0.34
    tube.bottom_radius = 0.5
    tube.height = 3.4
    tube.radial_segments = 12
    tube.rings = 1
    tube.cap_top = false
    tube.cap_bottom = false
    _beam.mesh = tube
    _beam.material_override = _beam_mat
    _beam.position.y = 1.75
    _beam.visibility_range_end = 75.0
    _beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(_beam)


func _part(which: String, parent: Node3D) -> void:
    var node := MeshInstance3D.new()
    node.mesh = _meshes[which]
    node.visibility_range_end = 95.0
    parent.add_child(node)


func open(game: Node3D) -> void:
    var tween := create_tween()
    # Le coffre se ramasse, frémit, puis le couvercle s'ouvre en grand
    tween.tween_property(_body, "scale", Vector3(1.1, 0.84, 1.1), 0.12).set_ease(Tween.EASE_OUT)
    for k in 4:
        tween.tween_property(_body, "rotation:z", 0.05 if k % 2 == 0 else -0.05, 0.05)
    tween.tween_property(_body, "rotation:z", 0.0, 0.03)
    tween.tween_callback(func() -> void:
        _beam.visible = false
        game.show_burst(global_position + Vector3(0, 0.95, 0), Color(1.0, 0.86, 0.4), 26, 5.0)
        game.show_burst(global_position + Vector3(0, 0.95, 0), Color(0.5, 0.95, 1.0), 16, 3.0))
    tween.tween_property(_body, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
    tween.parallel().tween_property(_lid, "rotation:x", -1.95, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func _make() -> void:
    var pearl := Color(0.9, 0.93, 1.0)
    var blue := Color(0.12, 0.24, 0.6)
    var gold := Color(1.0, 0.76, 0.24)
    var cyan := Color(0.45, 0.95, 1.0)
    var base := Kit.new()
    # Cuve galbée bleu nuit, cerclée d'or, posée sur quatre griffes
    base.loft([[Vector3(0, 0.1, 0), 0.5, 0.3, blue.darkened(0.25), null, 3.4], [Vector3(0, 0.2, 0), 0.58, 0.36, blue, null, 3.4], [Vector3(0, 0.44, 0), 0.63, 0.4, blue.lightened(0.06), null, 3.4], [Vector3(0, 0.55, 0), 0.61, 0.385, blue, null, 3.4]], 28)
    for ring: Array in [[0.16, 0.56, 0.345, 0.05], [0.52, 0.65, 0.42, 0.075]]:
        base.loft([[Vector3(0, ring[0] - ring[3] / 2.0, 0), ring[1], ring[2], gold, null, 3.4], [Vector3(0, ring[0], 0), ring[1] + 0.02, ring[2] + 0.02, gold.lightened(0.12), null, 3.4], [Vector3(0, ring[0] + ring[3] / 2.0, 0), ring[1], ring[2], gold, null, 3.4]], 28, Vector3.RIGHT, Vector3.BACK, Kit.METAL)
    for sx: float in [-1.0, 1.0]:
        for sz: float in [-1.0, 1.0]:
            base.tube([Vector3(sx * 0.5, 0.46, sz * 0.31), Vector3(sx * 0.6, 0.24, sz * 0.38), Vector3(sx * 0.62, 0.06, sz * 0.4), Vector3(sx * 0.72, 0.0, sz * 0.48)], [0.045, 0.06, 0.055, 0.015], gold, 8, Kit.METAL)
        # Ailes sculptées sur les côtés
        for k in 3:
            var y := 0.44 - k * 0.1
            base.tube([Vector3(sx * 0.6, y - 0.04, 0.14), Vector3(sx * (0.72 + k * 0.01), y + 0.05, 0.0), Vector3(sx * (0.76 - k * 0.03), y + 0.13, -0.24 + k * 0.06)], [0.05, 0.045, 0.006], pearl, 7, Kit.MATTE, 0.5)
    # Intérieur lumineux, caché par le couvercle
    base.loft([[Vector3(0, 0.555, 0), 0.54, 0.31, cyan, null, 3.4], [Vector3(0, 0.56, 0), 0.3, 0.17, Color(1, 1, 0.9), null, 3.0], [Vector3(0, 0.561, 0), 0.01, 0.01, Color.WHITE, null, 3.0]], 24, Vector3.RIGHT, Vector3.BACK, Kit.GLOW)
    for k in 5:
        var x := -0.4 + k * 0.2
        base.loft([[Vector3(x, 0.24, 0.385), 0.025, 0.012, cyan], [Vector3(x, 0.32, 0.405), 0.04, 0.016, cyan], [Vector3(x, 0.4, 0.41), 0.005, 0.005, Color.WHITE]], 6, Vector3.RIGHT, Vector3.BACK, Kit.GLOW)
    # Couvercle nacré en coque, charnière à l'arrière
    var lid := Kit.new()
    var rings := []
    for q: Array in [[0.0, 0.62, 0.4], [0.1, 0.6, 0.385], [0.2, 0.52, 0.33], [0.27, 0.38, 0.235], [0.305, 0.18, 0.11], [0.31, 0.01, 0.01]]:
        rings.append([Vector3(0, q[0], 0.36), q[1], q[2], pearl.darkened(0.04 * float(q[0] < 0.05)), null, 3.0])
    lid.loft(rings, 28)
    lid.loft([[Vector3(0, -0.02, 0.36), 0.64, 0.415, gold, null, 3.4], [Vector3(0, 0.05, 0.36), 0.64, 0.415, gold, null, 3.4]], 28, Vector3.RIGHT, Vector3.BACK, Kit.METAL)
    for x: float in [-0.36, 0.36]:
        lid.tube([Vector3(x, 0.03, -0.05), Vector3(x, 0.2, 0.06), Vector3(x * 0.96, 0.29, 0.36), Vector3(x, 0.2, 0.66), Vector3(x, 0.02, 0.77)], [0.045, 0.05, 0.05, 0.05, 0.045], gold, 8, Kit.METAL)
    # Emblème : cristal serti dans un soleil d'or
    for k in 8:
        var a := k * TAU / 8.0 + 0.39
        lid.tube([Vector3(cos(a) * 0.09, 0.02 + sin(a) * 0.09, 0.79), Vector3(cos(a) * 0.19, 0.02 + sin(a) * 0.19, 0.8)], [0.03, 0.004], gold, 5, Kit.METAL)
    lid.lathe(Vector3(0, 0.02, 0.76), Vector3.BACK, [[0, 0.13], [0.05, 0.12], [0.06, 0.09], [0.03, 0.08]], gold, 18, Kit.METAL)
    lid.loft([[Vector3(0, -0.08, 0.81), 0.005, 0.005, cyan], [Vector3(0, 0.02, 0.82), 0.075, 0.05, cyan], [Vector3(0, 0.12, 0.81), 0.005, 0.005, Color.WHITE]], 6, Vector3.RIGHT, Vector3.BACK, Kit.GLOW)
    lid.loft([[Vector3(0, 0.28, 0.36), 0.1, 0.07, cyan.darkened(0.2)], [Vector3(0, 0.36, 0.36), 0.12, 0.085, cyan], [Vector3(0, 0.5, 0.36), 0.005, 0.005, Color.WHITE]], 6, Vector3.RIGHT, Vector3.BACK, Kit.GLOW)
    _meshes = {"base": base.commit(true), "couvercle": lid.commit(true)}
    var shader := Shader.new()
    shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never;
void fragment() {
    float swirl = 0.6 + 0.4 * sin(UV.x * 18.85 + UV.y * 9.0 - TIME * 2.2);
    float spark = smoothstep(0.92, 1.0, sin(UV.x * 44.0 + floor(UV.y * 5.0)) * sin(UV.y * 40.0 + TIME * 3.0));
    ALBEDO = mix(vec3(1.0, 0.78, 0.3), vec3(0.4, 0.9, 1.0), 1.0 - UV.y) * (swirl + spark * 2.0);
    ALPHA = 0.3 * UV.y * UV.y * smoothstep(1.0, 0.9, UV.y);
}
"""
    _beam_mat = ShaderMaterial.new()
    _beam_mat.shader = shader
