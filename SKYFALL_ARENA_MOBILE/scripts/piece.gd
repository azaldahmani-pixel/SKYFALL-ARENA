extends StaticBody3D
# Forge céleste : une construction en lumière solide (pont, rempart ou pilier).

const Kit := preload("res://scripts/kit.gd")

const COST := 20.0
const LIFE := 60.0
const PILLAR := 4.2
const KINDS := {
    "pont": {"name": "Pont", "health": 130.0},
    "rempart": {"name": "Rempart", "health": 150.0},
    "pilier": {"name": "Pilier", "health": 170.0},
}

static var _meshes := {}
static var _shader: Shader

var id := ""
var kind := ""
var health := 150.0
var age := 0.0
var rise := PILLAR
var game: Node3D

var _mat := ShaderMaterial.new()
var _column: CollisionShape3D


func setup(owner_game: Node3D, piece_id: String, piece_kind: String, tint: Color, height: float) -> void:
    game = owner_game
    id = piece_id
    kind = piece_kind
    rise = height
    health = KINDS[kind]["health"]
    collision_layer = 1
    collision_mask = 0
    match kind:
        "pont":
            _shape(Vector3(0, -0.15, -3.6), Vector3(2.8, 0.3, 8.0))
        "rempart":
            for k in 5:
                var a := (k - 2) * 0.26
                var shape := _shape(Vector3.ZERO, Vector3(0.9, 2.8, 0.22))
                shape.transform = Transform3D(Basis(Vector3.UP, -a), Vector3(sin(a) * 3.3, 1.4, 3.3 - cos(a) * 3.3))
        "pilier":
            _column = CollisionShape3D.new()
            var form := CylinderShape3D.new()
            form.radius = 1.3
            form.height = height
            _column.shape = form
            _column.position.y = -height / 2.0
            add_child(_column)
    var node := MeshInstance3D.new()
    node.mesh = _mesh(kind)
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    if kind == "pilier":
        node.scale.y = height / PILLAR
    if _shader == null:
        _shader = _make_shader()
    _mat.shader = _shader
    _mat.set_shader_parameter("tint", tint)
    _mat.set_shader_parameter("mode", ["pont", "rempart", "pilier"].find(kind))
    node.material_override = _mat
    add_child(node)


func _shape(at: Vector3, size: Vector3) -> CollisionShape3D:
    var shape := CollisionShape3D.new()
    var form := BoxShape3D.new()
    form.size = size
    shape.shape = form
    shape.position = at
    add_child(shape)
    return shape


func _physics_process(delta: float) -> void:
    age += delta
    if age < 0.7:
        _mat.set_shader_parameter("grow", age / 0.4)
        if _column:
            _lift()
    elif age > LIFE - 4.0:
        _mat.set_shader_parameter("fade", 0.55 + 0.45 * sin(age * 14.0))
        if age > LIFE:
            shatter(false)


# Le pilier sort du sol et soulève ceux qui se tiennent dessus.
func _lift() -> void:
    var top := rise * smoothstep(0.0, 0.4, age)
    _column.position.y = top - rise / 2.0
    for fighter in game.fighters:
        if not fighter.alive or not fighter.simulated or fighter.state != "sol":
            continue
        var offset: Vector3 = fighter.global_position - global_position
        if Vector2(offset.x, offset.z).length() < 1.6 and offset.y < top + 0.05 and offset.y > -1.0:
            fighter.global_position.y = global_position.y + top + 0.04
            fighter.velocity.y = 0.0


# Appelé par les tirs. Le réseau transmet les mêmes dégâts à tout le monde.
func damage_piece(amount: float) -> void:
    if health <= 0.0:
        return
    health -= amount
    _mat.set_shader_parameter("damage", 1.0 - health / float(KINDS[kind]["health"]))
    if health <= 0.0:
        shatter(true)


func shatter(loud: bool) -> void:
    game.forget_piece(self)
    if loud:
        game.sound_at("brise", global_position + Vector3(0, 1, 0))
    var middle := global_transform * {"pont": Vector3(0, 0, -3.5), "rempart": Vector3(0, 1.4, 0), "pilier": Vector3(0, 2.0, 0)}[kind] as Vector3
    game.show_burst(middle, _mat.get_shader_parameter("tint"), 26 if loud else 12, 6.0)
    queue_free()


static func _mesh(which: String) -> ArrayMesh:
    if _meshes.has(which):
        return _meshes[which]
    var kit := Kit.new()
    # Rouge = arête pleine ; noir = vitre de lumière
    var pane := Color(0, 0, 0)
    var edge := Color(1, 0, 0)
    match which:
        "pont":
            kit.box(Vector3(0, -0.12, -3.6), Vector3(2.6, 0.2, 7.9), pane)
            for x: float in [-1.34, 1.34]:
                kit.box(Vector3(x, -0.11, -3.6), Vector3(0.16, 0.34, 8.0), edge, 0.03)
            for k in 5:
                kit.box(Vector3(0, -0.24, 0.3 - k * 1.95), Vector3(2.7, 0.1, 0.16), edge)
        "rempart":
            for k in 5:
                var a := (k - 2) * 0.26
                kit.xf = Transform3D(Basis(Vector3.UP, -a), Vector3(sin(a) * 3.3, 0, 3.3 - cos(a) * 3.3))
                kit.box(Vector3(0, 1.4, 0), Vector3(0.88, 2.7, 0.1), pane)
                kit.box(Vector3(0, 0.06, 0), Vector3(0.95, 0.14, 0.26), edge, 0.03)
                # Crête en pointes de cristal
                var tall := 0.55 - absf(k - 2) * 0.12
                kit.loft([[Vector3(0, 2.72, 0), 0.44, 0.1, edge], [Vector3(0, 2.84, 0), 0.4, 0.1, edge], [Vector3(0, 2.84 + tall, 0), 0.02, 0.02, edge]], 4)
            for s: float in [-1.0, 1.0]:
                var a := s * 0.66
                kit.xf = Transform3D(Basis(Vector3.UP, -a), Vector3(sin(a) * 3.3, 0, 3.3 - cos(a) * 3.3))
                kit.box(Vector3(0, 1.4, 0), Vector3(0.12, 2.8, 0.22), edge, 0.03)
        "pilier":
            kit.loft([[Vector3(0, 0, 0), 1.2, 1.2, pane], [Vector3(0, PILLAR - 0.1, 0), 1.2, 1.2, pane]], 6)
            for y: float in [0.06, PILLAR - 0.1]:
                kit.loft([[Vector3(0, y - 0.1, 0), 1.3, 1.3, edge], [Vector3(0, y + 0.1, 0), 1.3, 1.3, edge]], 6)
            for k in 6:
                var a := k * TAU / 6.0
                kit.box(Vector3(cos(a) * 1.2, PILLAR / 2.0, sin(a) * 1.2), Vector3(0.14, PILLAR - 0.1, 0.14), edge)
    _meshes[which] = kit.commit()
    return _meshes[which]


static func _make_shader() -> Shader:
    var shader := Shader.new()
    shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.3, 0.9, 1.0);
uniform float grow = 0.0;
uniform float damage = 0.0;
uniform float fade = 1.0;
uniform int mode = 0;
varying vec3 pos;
varying float edge;
float hexagon(vec2 p) {
    vec2 s = vec2(1.0, 1.7320508);
    vec4 c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
    vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
    vec2 g = dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw;
    g = abs(g);
    return max(dot(g, vec2(0.5, 0.8660254)), g.x);
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.5); }
void vertex() {
    pos = VERTEX;
    edge = COLOR.r;
}
void fragment() {
    vec2 p = mode == 0 ? pos.xz : (mode == 1 ? vec2(atan(pos.x, 3.3 - pos.z) * 3.3, pos.y) : vec2(atan(pos.x, pos.z) * 1.2, pos.y));
    // Apparition : la lumière se dessine le long de la construction
    float along = mode == 0 ? (0.4 - pos.z) / 8.0 : (mode == 1 ? pos.y / 3.5 : 0.0);
    if (along > grow) { discard; }
    float front = smoothstep(0.12, 0.0, grow - along) * step(grow, 1.1);
    float cell = hexagon(p * 1.9);
    float line = smoothstep(0.43, 0.49, cell);
    float pulse = 0.5 + 0.5 * sin(TIME * 2.5 - p.y * 1.5);
    // Fissures blanches quand la construction est touchée
    float crack = damage > 0.02 ? smoothstep(0.06, 0.0, abs(sin(p.x * 3.1 + sin(p.y * 4.3) * 1.7) * sin(p.y * 2.7 + sin(p.x * 3.9) * 1.9))) * damage : 0.0;
    vec3 glass = tint * (0.55 + 0.25 * pulse) + line * 0.35 * tint;
    ALBEDO = mix(glass, mix(tint, vec3(1.0), 0.45), edge) + vec3(crack + front);
    ALPHA = clamp(mix(0.3 + line * 0.35, 0.95, edge) + crack * 0.6 + front, 0.0, 1.0) * fade;
}
"""
    return shader
