extends Node3D
# Relique telle qu'on la voit sur un personnage : ailes dans le dos, égide au bras…

const Kit := preload("res://scripts/kit.gd")
const Reliques := preload("res://scripts/reliques.gd")

var id := ""
var active := false
var _open := 0.0
var _time := randf() * 9.0
var _feathers: Array[Node3D] = []
var _rest := MeshInstance3D.new()
var _dome: MeshInstance3D
var _dome_mat: ShaderMaterial

static var _dome_shader: Shader


# Renvoie l'os qui porte la relique et sa place.
func build(relic: String) -> Array:
    id = relic
    var spot: Array = {
        "ailes": [2, Vector3(0, 0.12, 0.13)], "egide": [6, Vector3(-0.075, -0.12, 0.0)], "comete": [2, Vector3(0, 0.02, 0.27)],
        "voile": [2, Vector3(0.0, 0.06, 0.24)], "sablier": [0, Vector3(-0.2, -0.05, 0.06)], "etoile": [2, Vector3(0.42, 0.42, 0.12)],
    }[id]
    add_child(_rest)
    match id:
        "ailes":
            _rest.mesh = Reliques._mesh("ailes_repos", func(kit: Kit) -> void: _wing_rest(kit))
            for s: float in [-1.0, 1.0]:
                for k in 8:
                    var pivot := Node3D.new()
                    pivot.position = Vector3(s * 0.05, 0.03 - k * 0.012, k * 0.008)
                    pivot.set_meta("s", s)
                    pivot.set_meta("k", k)
                    add_child(pivot)
                    var node := MeshInstance3D.new()
                    node.mesh = Reliques._mesh("plume%d%d" % [s, k], func(kit: Kit) -> void: Reliques.feather(kit, s, 1.42 - absf(k - 2.0) * 0.13))
                    pivot.add_child(node)
                    _feathers.append(pivot)
        "egide":
            _rest.mesh = Reliques._mesh("egide", func(kit: Kit) -> void: Reliques._shield(kit))
            if _dome_shader == null:
                _dome_shader = Shader.new()
                _dome_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float force = 0.0;
uniform float hit = 0.0;
float hex(vec2 p) {
    vec2 r = vec2(1.0, 1.732);
    vec2 a = mod(p, r) - r * 0.5;
    vec2 b = mod(p - r * 0.5, r) - r * 0.5;
    vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
    return max(dot(g, vec2(0.5, 0.866)), g.x);
}
void fragment() {
    float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
    float line = smoothstep(0.42, 0.49, hex(UV * vec2(15.0, 13.0)));
    float edge = 1.0 - smoothstep(0.0, 0.12, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
    ALBEDO = mix(vec3(0.25, 0.8, 1.0), vec3(1.0), clamp(line * 0.4 + hit, 0.0, 1.0));
    ALPHA = force * clamp(0.1 + line * 0.22 + rim * 0.25 + edge * 0.5 + hit * 0.5, 0.0, 0.9);
}
"""
            _dome_mat = ShaderMaterial.new()
            _dome_mat.shader = _dome_shader
            _dome = MeshInstance3D.new()
            _dome.mesh = _front()
            _dome.material_override = _dome_mat
            _dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            _dome.visible = false
        "comete": _rest.mesh = Reliques._mesh("comete", func(kit: Kit) -> void: Reliques._heart(kit))
        "voile":
            _rest.mesh = Reliques._mesh("voile", func(kit: Kit) -> void: Reliques._mask(kit))
            _rest.rotation = Vector3(0.0, PI, 0.0)
        "sablier": _rest.mesh = Reliques._mesh("sablier", func(kit: Kit) -> void: Reliques._hourglass(kit))
        "etoile": _rest.mesh = Reliques._mesh("etoile", func(kit: Kit) -> void: Reliques._star(kit))
    for node: Node in find_children("*", "MeshInstance3D", true, false):
        node.visibility_range_end = 90.0
    update(0.0)
    return spot


static func _wing_rest(kit: Kit) -> void:
    # Ailes repliées : deux éventails serrés contre le dos
    kit.box(Vector3(0, 0.02, 0.0), Vector3(0.13, 0.09, 0.04), Color(0.85, 0.62, 0.28), 0.014, Kit.METAL)
    kit.ball(Vector3(0, 0.02, 0.026), Vector3(0.022, 0.03, 0.012), Color(1.0, 0.85, 0.45), 10, 8, Kit.GLOW)
    for s: float in [-1.0, 1.0]:
        kit.tube([Vector3(s * 0.05, 0.03, 0.01), Vector3(s * 0.13, 0.15, 0.03), Vector3(s * 0.19, 0.08, 0.04)], [0.022, 0.026, 0.02], Color(0.9, 0.7, 0.36), 8, Kit.METAL)
        for k in 6:
            kit.xf = Transform3D(Basis(Vector3.BACK, s * (-1.32 - k * 0.055)) * Basis(Vector3.RIGHT, 0.25), Vector3(s * (0.185 - k * 0.018), 0.12 - k * 0.012, 0.03 + k * 0.007))
            Reliques.feather(kit, s, 0.68 - k * 0.055)
        kit.xf = Transform3D.IDENTITY


# Portion de sphère devant soi.
static func _front() -> ArrayMesh:
    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    for r in 9:
        for c in 17:
            var u := c / 16.0
            var v := r / 8.0
            var a := (u - 0.5) * 2.3
            var h := (0.5 - v) * 1.7
            var d := Vector3(sin(a) * cos(h), sin(h), -cos(a) * cos(h))
            tool.set_uv(Vector2(u, v))
            tool.set_normal(d)
            tool.add_vertex(d * Vector3(1.15, 1.35, 1.15))
    for r in 8:
        for c in 16:
            var k := r * 17 + c
            for q: int in [k, k + 1, k + 18, k, k + 18, k + 17]:
                tool.add_index(q)
    return tool.commit()


# Le dôme suit le combattant, pas l'os du bras.
func dome_on(fighter: Node3D) -> void:
    if _dome and _dome.get_parent() == null:
        fighter.add_child(_dome)
        _dome.position = Vector3(0, 1.05, 0.05)


func struck() -> void:
    if _dome_mat:
        _dome_mat.set_shader_parameter("hit", 1.0)
        create_tween().tween_method(func(x: float) -> void: _dome_mat.set_shader_parameter("hit", x), 1.0, 0.0, 0.3)


func update(delta: float) -> void:
    _time += delta
    _open = move_toward(_open, 1.0 if active else 0.0, delta * 4.0)
    match id:
        "ailes":
            _rest.visible = _open < 0.15
            var beat := sin(_time * 9.0)
            for pivot in _feathers:
                pivot.visible = _open > 0.0
                var s: float = pivot.get_meta("s")
                var k: int = pivot.get_meta("k")
                var wide := 0.62 - k * 0.2 + (beat * 0.34 - 0.06) * (1.0 - k * 0.03) + sin(_time * 9.0 - 0.9) * 0.05 * k
                pivot.rotation = Vector3(0.0, -s * 0.22 * _open, s * lerpf(-1.4, wide, 1.0 - pow(1.0 - _open, 3.0)))
                pivot.scale = Vector3.ONE * lerpf(0.35, 1.0, _open)
        "egide":
            _rest.transform = Transform3D.IDENTITY.scaled(Vector3.ONE * 0.62)
            if _open > 0.0 and _dome and _dome.is_inside_tree():
                # Bouclier levé : il fait face au danger, quel que soit le bras
                var body := _dome.get_parent() as Node3D
                var face := Basis(body.global_basis.get_rotation_quaternion() * Quaternion(Vector3.UP, -PI / 2.0))
                var held := global_basis.get_rotation_quaternion().slerp(face.get_rotation_quaternion(), _open)
                _rest.global_transform = Transform3D(Basis(held).scaled(Vector3.ONE * lerpf(0.62, 1.12, _open)), global_position - body.global_basis.z * 0.12 * _open)
            if _dome:
                _dome.visible = _open > 0.0
                _dome.scale = Vector3.ONE * lerpf(0.4, 1.0, _open)
                _dome_mat.set_shader_parameter("force", _open)
        "comete":
            _rest.rotation.y = _time * (1.2 + _open * 9.0)
            _rest.position.y = sin(_time * 2.0) * 0.015
            _rest.scale = Vector3.ONE * (0.72 + _open * 0.5 + sin(_time * 3.2) * 0.03)
        "voile":
            _rest.position.y = sin(_time * 1.6) * 0.02
            _rest.scale = Vector3.ONE * 0.85
        "sablier":
            _rest.rotation = Vector3(0, 0, sin(_time * 2.4) * 0.12)
        "etoile":
            _rest.position = Vector3(sin(_time * 0.9) * 0.03, sin(_time * 1.7) * 0.04, 0)
            _rest.rotation.y = -_time * 2.2


func _exit_tree() -> void:
    if is_queued_for_deletion() and is_instance_valid(_dome):
        _dome.queue_free()
