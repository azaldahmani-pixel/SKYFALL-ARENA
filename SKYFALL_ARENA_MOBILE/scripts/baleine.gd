extends Node3D
# Baleine céleste : elle traverse le ciel avec tous les combattants sur le dos.

const Kit := preload("res://scripts/kit.gd")

const SPEED := 23.0
const HALF := 440.0           # demi-longueur du trajet
const HEIGHT := 155.0
const FIRST_CALL := 82.0      # avant, on est encore trop loin de l'île
const LAST_CALL := 765.0      # distance où tout le monde doit avoir sauté
const DECK := Vector2(4.6, 16.0)
const DECK_Y := 7.35

var angle := 0.0
var shift := 0.0
var travelled := 0.0

var _tail: Array[Node3D] = []
var _fins: Array[Node3D] = []
var _time := 0.0
var _voice := AudioStreamPlayer3D.new()
var _song := 3.0


# angle : cap de la baleine ; shift : écart entre son trajet et le centre de l'île
func setup(heading: float, offset: float, song: AudioStream) -> void:
    angle = heading
    shift = offset
    var skin := ShaderMaterial.new()
    skin.shader = _make_shader()
    var body := Kit.new()
    var rings := []
    # Du museau (−z) à la naissance de la queue
    for q: Array in [[-31.0, -0.6, 0.6, 0.5], [-30.0, -0.5, 3.0, 2.2], [-27.0, -0.2, 5.4, 4.0], [-21.0, 0.0, 7.3, 5.9], [-12.0, 0.0, 8.3, 7.0], [0.0, 0.0, 8.3, 7.1], [10.0, 0.2, 7.0, 6.4], [18.0, 0.7, 5.0, 5.0], [24.0, 1.3, 3.3, 3.5]]:
        rings.append([Vector3(0, q[1], q[0]), q[2], q[3], Color.WHITE])
    body.loft(rings, 32, Vector3.RIGHT, Vector3.UP)
    _add(body, self, skin)
    # Queue articulée
    var parent: Node3D = self
    var steps := [[Vector3(0, 1.3, 23.5), 3.35, 3.55, 2.0, 2.2, 9.0], [Vector3(0, 0.3, 8.7), 2.05, 2.25, 1.0, 1.1, 8.0]]
    for q: Array in steps:
        var joint := Node3D.new()
        joint.position = q[0]
        parent.add_child(joint)
        var part := Kit.new()
        part.loft([[Vector3.ZERO, q[1], q[2], Color.WHITE], [Vector3(0, 0.3, q[5]), q[3], q[4], Color.WHITE]], 24, Vector3.RIGHT, Vector3.UP)
        _add(part, joint, skin)
        _tail.append(joint)
        parent = joint
    var fluke := Node3D.new()
    fluke.position = Vector3(0, 0.3, 7.6)
    parent.add_child(fluke)
    var wings := Kit.new()
    for s: float in [-1.0, 1.0]:
        wings.tube([Vector3(0, 0, 0), Vector3(s * 3.5, 0.2, 1.6), Vector3(s * 7.5, 0.5, 4.4), Vector3(s * 10.0, 0.7, 7.6)], [1.5, 1.9, 1.3, 0.05], Color.WHITE, 12, Kit.MATTE, 0.24)
    _add(wings, fluke, skin)
    _tail.append(fluke)
    # Nageoires
    for s: float in [-1.0, 1.0]:
        var fin := Node3D.new()
        fin.position = Vector3(s * 7.3, -2.4, -13.0)
        add_child(fin)
        var kit := Kit.new()
        kit.tube([Vector3(-s * 0.8, 0, 0), Vector3(s * 4.0, -0.5, 1.6), Vector3(s * 9.0, -1.0, 5.0), Vector3(s * 13.0, -0.6, 10.0)], [1.7, 2.2, 1.7, 0.06], Color.WHITE, 12, Kit.MATTE, 0.22)
        _add(kit, fin, skin)
        _fins.append(fin)
    # Yeux, sillons lumineux, évent et selle de cristal
    var glow := Kit.new()
    var gold := Color(1.0, 0.82, 0.35)
    var cyan := Color(0.4, 0.95, 1.0)
    for s: float in [-1.0, 1.0]:
        glow.ball(Vector3(s * 6.05, -0.6, -24.0), Vector3(0.35, 0.62, 0.62), Color(1, 0.96, 0.8), 14, 10, Kit.GLOW)
        glow.tube([Vector3(s * 1.0, -1.9, -29.9), Vector3(s * 4.7, -2.0, -26.4), Vector3(s * 6.5, -2.6, -21.6), Vector3(s * 7.2, -2.4, -17.5)], [0.05, 0.11, 0.1, 0.02], cyan, 6, Kit.GLOW)
        for k in 4:
            var x := s * (0.9 + k * 1.35)
            var path := []
            for z: float in [-27.0, -21.0, -12.0, -2.0, 6.0]:
                var wide: float = {-27.0: 5.4, -21.0: 7.3, -12.0: 8.3, -2.0: 8.3, 6.0: 7.5}[z]
                var tall: float = {-27.0: 4.0, -21.0: 5.9, -12.0: 7.0, -2.0: 7.1, 6.0: 6.65}[z]
                path.append(Vector3(x * wide / 8.3, -sqrt(maxf(0.05, 1.0 - pow(x / 8.3, 2.0))) * tall - 0.02, z))
            glow.tube(path, [0.03, 0.09, 0.1, 0.09, 0.02], cyan, 5, Kit.GLOW)
    glow.xf = Transform3D(Basis.IDENTITY.scaled(Vector3(1, 1, DECK.y / DECK.x)), Vector3.ZERO)
    var r := DECK.x + 0.5
    glow.lathe(Vector3(0, DECK_Y - 1.5, 0), Vector3.UP, [[0, r * 0.6], [1.1, r], [1.5, r], [1.5, 0.0]], Color(0.82, 0.92, 1.0), 40)
    glow.lathe(Vector3(0, DECK_Y - 0.02, 0), Vector3.UP, [[0, r], [0.12, r], [0.12, r - 0.22], [0.0, r - 0.22]], gold, 40, Kit.METAL)
    glow.lathe(Vector3(0, DECK_Y, 0), Vector3.UP, [[0, r * 0.62], [0.02, r * 0.6], [0.02, r * 0.57]], cyan, 40, Kit.GLOW)
    glow.xf = Transform3D.IDENTITY
    for k in 10:
        var a := k * TAU / 10.0 + 0.31
        var p := Vector3(cos(a) * r, DECK_Y, sin(a) * r * DECK.y / DECK.x)
        glow.loft([[p, 0.16, 0.16, cyan.darkened(0.3)], [p + Vector3(0, 1.0, 0), 0.24, 0.24, cyan], [p + Vector3(0, 1.7, 0), 0.02, 0.02, Color.WHITE]], 6, Vector3.RIGHT, Vector3.BACK, Kit.GLOW)
    _add(glow, self, null)
    # Poussière d'étoiles dans son sillage
    var trail := CPUParticles3D.new()
    var star := SphereMesh.new()
    star.radius = 0.16
    star.height = 0.32
    star.radial_segments = 5
    star.rings = 2
    var shine := StandardMaterial3D.new()
    shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    shine.albedo_color = Color(0.75, 0.95, 1.0)
    star.material = shine
    trail.mesh = star
    trail.amount = 70
    trail.lifetime = 5.0
    trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    trail.emission_box_extents = Vector3(8, 5, 22)
    trail.local_coords = false
    trail.gravity = Vector3(0, -0.6, 0)
    trail.initial_velocity_max = 0.8
    trail.scale_amount_min = 0.3
    trail.scale_amount_max = 1.2
    add_child(trail)
    _voice.stream = song
    _voice.unit_size = 60.0
    _voice.max_distance = 700.0
    add_child(_voice)
    advance(0.0)


func _add(kit: Kit, parent: Node3D, mat: Material) -> void:
    var node := MeshInstance3D.new()
    node.mesh = kit.commit()
    node.material_override = mat
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(node)


func direction() -> Vector3:
    return Vector3(cos(angle), 0, sin(angle))


# Point du trajet à cette distance du départ, vu du dessus.
func at(distance: float) -> Vector2:
    var dir := Vector2.from_angle(angle)
    return dir * (distance - HALF) + dir.orthogonal() * shift


func advance(distance: float) -> void:
    travelled = distance
    place(distance)


# Se montre à cette distance du départ, sans changer le trajet.
func place(distance: float) -> void:
    var p := at(distance)
    global_position = Vector3(p.x, HEIGHT + sin(distance * 0.03) * 2.0, p.y)
    rotation = Vector3(cos(distance * 0.03) * 0.02, atan2(-cos(angle), -sin(angle)), 0)


func gone() -> bool:
    return travelled > HALF * 2.0 + 260.0


func _process(delta: float) -> void:
    _time += delta
    _tail[0].rotation.x = sin(_time * 1.1) * 0.13
    _tail[1].rotation.x = sin(_time * 1.1 - 0.7) * 0.2
    _tail[2].rotation.x = sin(_time * 1.1 - 1.5) * 0.38
    for i in 2:
        var s := i * 2 - 1
        _fins[i].rotation = Vector3(0.1 * sin(_time * 0.9), 0, s * (-0.12 + sin(_time * 0.9) * 0.24))
    _song -= delta
    if _song < 0.0:
        _song = 13.0
        _voice.play()


static func _make_shader() -> Shader:
    var shader := Shader.new()
    shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec3 pos;
varying vec3 up;
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.5); }
void vertex() {
    pos = VERTEX;
    up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
    // Dos nuit étoilée, flancs violets, ventre lumineux
    float h = normalize(up).y;
    vec3 color = mix(vec3(0.62, 0.9, 1.0), vec3(0.3, 0.26, 0.85), smoothstep(-0.75, -0.05, h));
    color = mix(color, vec3(0.05, 0.09, 0.36), smoothstep(-0.1, 0.65, h));
    float veil = sin(pos.x * 0.35 + sin(pos.z * 0.22 + TIME * 0.25) * 2.0) * sin(pos.z * 0.16 - TIME * 0.18 + pos.y * 0.3);
    color += vec3(0.32, 0.12, 0.55) * smoothstep(0.25, 1.0, veil) * 0.55;
    color += vec3(0.05, 0.4, 0.5) * smoothstep(0.35, 1.0, -veil) * 0.5;
    vec3 cell = floor(pos * 0.85);
    float rnd = hash(cell);
    float dot_size = length(fract(pos * 0.85) - 0.5);
    float star = step(0.8, rnd) * smoothstep(0.2, 0.05, dot_size) * (0.55 + 0.45 * sin(TIME * (1.0 + rnd * 3.0) + rnd * 40.0));
    float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
    ALBEDO = color + vec3(0.85, 0.95, 1.0) * star + vec3(0.25, 0.8, 1.0) * rim * 0.75;
}
"""
    return shader
