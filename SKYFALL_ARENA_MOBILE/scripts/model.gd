extends Node3D
# Personnage construit et animé uniquement par le code.

var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var glider: Node3D
var gun: MeshInstance3D
var muzzle: Node3D
var _time := 0.0


static func material(color: Color, glow := 0.0) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = 0.7
    if glow > 0.0:
        mat.emission_enabled = true
        mat.emission = color
        mat.emission_energy_multiplier = glow
    return mat


func build(color: Color) -> void:
    var suit := material(color.darkened(0.25))
    var armor := material(Color(0.12, 0.16, 0.27))
    var neon := material(color.lightened(0.25), 1.2)
    _box(self, Vector3(0.62, 0.68, 0.34), Vector3(0, 1.15, 0), suit)
    _box(self, Vector3(0.46, 0.3, 0.4), Vector3(0, 1.28, 0), armor)
    _box(self, Vector3(0.36, 0.44, 0.16), Vector3(0, 1.2, 0.24), armor)
    _box(self, Vector3(0.08, 0.32, 0.04), Vector3(0, 1.2, 0.34), neon)
    _box(self, Vector3(0.4, 0.4, 0.4), Vector3(0, 1.72, 0), armor)
    _box(self, Vector3(0.34, 0.12, 0.06), Vector3(0, 1.74, -0.2), neon)
    arm_l = _limb(Vector3(-0.41, 1.44, 0), Vector3(0.17, 0.62, 0.2), suit)
    arm_r = _limb(Vector3(0.41, 1.44, 0), Vector3(0.17, 0.62, 0.2), suit)
    leg_l = _limb(Vector3(-0.17, 0.82, 0), Vector3(0.23, 0.8, 0.26), armor)
    leg_r = _limb(Vector3(0.17, 0.82, 0), Vector3(0.23, 0.8, 0.26), armor)

    gun = _box(self, Vector3(0.1, 0.15, 0.8), Vector3(0.3, 1.3, -0.65), neon)
    muzzle = Node3D.new()
    muzzle.position = Vector3(0.3, 1.32, -1.1)
    add_child(muzzle)

    glider = Node3D.new()
    glider.position.y = 2.7
    add_child(glider)
    for side: float in [-1.0, 1.0]:
        var wing := _box(glider, Vector3(1.7, 0.07, 1.0), Vector3(side * 0.8, 0, 0), neon)
        wing.rotation.z = -side * 0.22
    glider.visible = false


func set_weapon(color: Color, length: float) -> void:
    gun.material_override = material(color, 0.8)
    gun.scale.z = length
    muzzle.position.z = -0.65 - 0.45 * length


func animate(delta: float, speed: float, on_floor: bool, gliding: bool, dancing := false) -> void:
    glider.visible = gliding
    gun.visible = not gliding and not dancing
    var weight := minf(1.0, delta * 14.0)
    if dancing:
        _time += delta * 7.0
        position.y = absf(sin(_time)) * 0.18
        rotation.z = sin(_time) * 0.15
        rotation.y = sin(_time * 0.5) * 0.6
        _pose(2.6 + sin(_time) * 0.5, 2.6 - sin(_time) * 0.5, sin(_time) * 0.5, -sin(_time) * 0.5, weight)
        return
    position.y = 0.0
    rotation = Vector3.ZERO
    if gliding:
        _pose(2.9, 2.9, 0.3, -0.2, weight)
    elif not on_floor:
        _pose(1.2, 1.4, 0.7, -0.5, weight)
    elif speed > 0.5:
        _time += delta * speed * 1.7
        position.y = absf(sin(_time)) * 0.05
        _pose(1.2, 1.4, sin(_time) * 0.75, -sin(_time) * 0.75, weight)
    else:
        _time += delta * 2.0
        _pose(1.2 + sin(_time) * 0.04, 1.4, 0.0, 0.0, weight)


func _pose(al: float, ar: float, ll: float, lr: float, weight: float) -> void:
    arm_l.rotation.x = lerpf(arm_l.rotation.x, al, weight)
    arm_r.rotation.x = lerpf(arm_r.rotation.x, ar, weight)
    leg_l.rotation.x = lerpf(leg_l.rotation.x, ll, weight)
    leg_r.rotation.x = lerpf(leg_r.rotation.x, lr, weight)


func _limb(pos: Vector3, size: Vector3, mat: Material) -> Node3D:
    var pivot := Node3D.new()
    pivot.position = pos
    add_child(pivot)
    _box(pivot, size, Vector3(0, -size.y / 2.0, 0), mat)
    return pivot


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    node.mesh = mesh
    node.material_override = mat
    node.position = pos
    parent.add_child(node)
    return node
