extends Node3D
# Personnage animé. Les pieds sont posés au sol par cinématique inverse : ils ne patinent pas,
# suivent la pente et font de vrais pas quand on tourne sur place. Les mains tiennent l'arme.

const Kit := preload("res://scripts/kit.gd")
const Skins := preload("res://scripts/skins.gd")
const Items := preload("res://scripts/items.gd")
const Gliders := preload("res://scripts/gliders.gd")

const UPPER := 0.27
const LOWER := 0.25
const THIGH := 0.42
const SHIN := 0.41
const ANKLE := 0.09
# Pieds au repos : le droit recule, comme pour épauler
const REST := [Vector3(-0.13, 0, -0.1), Vector3(0.15, 0, 0.13)]
const REST_YAW := [0.12, -0.5]
# Allures : [vitesse, longueur du cycle, part du cycle au sol, levée du pied, rebond du bassin]
const GAITS := [[0.0, 1.0, 0.68, 0.05, -0.012], [1.8, 1.45, 0.61, 0.09, -0.02], [3.5, 2.0, 0.5, 0.16, 0.012], [5.0, 2.5, 0.41, 0.27, 0.034], [7.6, 3.5, 0.29, 0.45, 0.046], [11.0, 4.6, 0.25, 0.5, 0.05]]
const DRAW := {"pistolet": 0.42, "pompe": 0.62, "assaut": 0.55, "sniper": 0.68}

# État fourni par le combattant à chaque image
var move := Vector3.ZERO      # vitesse dans le repère du personnage
var on_floor := true
var carry := Vector3.ZERO     # déplacement du support (baleine) depuis la dernière image
var pose := "sol"             # sol, chute, plane, grappin, ailes, comete
var pitch := 0.0
var aiming := 0.0             # 1 = arme épaulée
var sprint := 0.0             # 1 = course à fond
var slope := Vector3.UP       # normale du sol, dans le repère du personnage
var reload := -1.0            # avancement 0..1, -1 = non
var using := -1.0             # avancement d'un soin
var guard := 0.0              # 1 = bouclier levé devant soi
var emote := ""

var skin_id := ""
var glider: Gliders
var held := {}
var steps := 0                # nombre de pas posés, pour les sons et la poussière
var step_at := Vector3.ZERO

var _skeleton := Skeleton3D.new()
var _body := MeshInstance3D.new()
var _pivot := Node3D.new()
var _item := Node3D.new()
var _item_mesh := MeshInstance3D.new()
var _item_part := MeshInstance3D.new()
var _ghost := Node3D.new()    # l'arme qu'on range, qui s'efface
var _launcher := MeshInstance3D.new()
var _glow := ShaderMaterial.new()
var _gear: Array[Dictionary] = []
var _cloak: Material
var _rot: Array[Quaternion] = []
var _global: Array[Transform3D] = []
var _hips := Vector3.ZERO
var _phase := 0.0             # en cycles : pied gauche posé à 0, pied droit à 0,5
var _time := randf() * 10.0
var _aim := 0.0
var _run := 0.0
var _guard := 0.0
var _kick := 0.0
var _cycle := 1.0
var _draw := 1.0
var _draw_time := 0.5
var _ghost_time := 0.0
var _dip := 0.0               # ressort vertical du bassin
var _dip_speed := 0.0
var _fall := 0.0
var _was_floor := true
var _lean := Vector3.ZERO
var _tilt := 0.0
var _speed := 0.0
var _flat := Vector3.ZERO
var _dir := Vector3.FORWARD
var _push := Vector3.ZERO     # accélération ressentie : le corps penche avec elle
var _gait := 0.0
var _settle := 1.0
var _hurt := Vector3.ZERO
var _foot: Array[Vector3] = [REST[0], REST[1]]
var _foot_yaw: Array[float] = [0.12, -0.5]
var _foot_pitch: Array[float] = [0.0, 0.0]
var _plant: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _plant_yaw: Array[float] = [0.0, 0.0]
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _from_yaw: Array[float] = [0.0, 0.0]
var _stepping: Array[float] = [1.0, 1.0]
var _planted := false
var _last_pose := "sol"

static var _launcher_mesh: ArrayMesh
static var _glow_shader: Shader


func _init() -> void:
    add_child(_pivot)
    _pivot.position.y = 0.95
    _pivot.add_child(_skeleton)
    _skeleton.position.y = -0.95
    for bone: Array in Skins.BONES:
        var i := _skeleton.add_bone(bone[0])
        var origin: Vector3 = bone[2]
        if bone[1] >= 0:
            _skeleton.set_bone_parent(i, bone[1])
            origin -= Skins.BONES[bone[1]][2]
        _skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, origin))
        _skeleton.set_bone_pose_position(i, origin)
        _rot.append(Quaternion.IDENTITY)
        _global.append(Transform3D(Basis.IDENTITY, bone[2]))
    _skeleton.add_child(_body)
    _skeleton.add_child(_item)
    _item.add_child(_item_mesh)
    _item.add_child(_item_part)
    # De loin, l'arme ne se distingue plus
    for node: MeshInstance3D in [_item_mesh, _item_part]:
        node.visibility_range_end = 75.0
    _skeleton.add_child(_ghost)
    for k in 2:
        _ghost.add_child(MeshInstance3D.new())
    _ghost.visible = false
    _skeleton.add_child(_launcher)
    if _launcher_mesh == null:
        _make_shared()
    _glow.shader = _glow_shader
    _launcher.mesh = _launcher_mesh
    _launcher.visible = false
    glider = Gliders.new()
    add_child(glider)
    glider.position = Vector3(0, 2.0, -0.05)


static func _make_shared() -> void:
    var kit := Kit.new()
    var cyan := Color(0.2, 0.95, 1.0)
    kit.lathe(Vector3(0, 0, 0.1), Vector3.FORWARD, [[0, 0.0], [0, 0.035], [0.05, 0.042], [0.16, 0.042], [0.18, 0.034], [0.26, 0.03], [0.26, 0.018]], Color(0.2, 0.24, 0.34), 14, Kit.METAL)
    kit.lathe(Vector3(0, 0, 0.0), Vector3.FORWARD, [[0, 0.043], [0.02, 0.043]], cyan, 14, Kit.GLOW)
    for k in 3:
        var a := k * TAU / 3.0
        var d := Vector3(cos(a), sin(a), 0)
        kit.tube([Vector3(0, 0, -0.15) + d * 0.012, Vector3(0, 0, -0.24) + d * 0.045, Vector3(0, 0, -0.2) + d * 0.075], [0.008, 0.008, 0.002], Color(0.8, 0.85, 0.95), 6, Kit.METAL)
    _launcher_mesh = kit.commit()
    # Objet qui se matérialise : grille de lumière qui balaie la forme puis s'éteint
    _glow_shader = Shader.new()
    _glow_shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform float force = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.4);
varying vec3 at;
void vertex() { at = VERTEX; VERTEX += NORMAL * 0.004; }
void fragment() {
    float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.6);
    float web = step(0.82, fract(at.z * 26.0 + at.y * 9.0));
    ALBEDO = mix(tint, vec3(1.0), 0.35 + 0.4 * rim) * 1.3;
    ALPHA = clamp(force * (0.62 + rim * 0.6 + web * 0.5) - (1.0 - force) * 0.35, 0.0, 1.0);
}
"""


func set_skin(id: String) -> void:
    skin_id = id
    _body.mesh = Skins.mesh_of(id)
    _body.skin = _skeleton.create_skin_from_rest_transforms()
    _body.skeleton = NodePath("..")
    # Boîte englobante large : évite que le corps disparaisse quand il s'étire
    _body.custom_aabb = AABB(Vector3(-1, -0.6, -1), Vector3(2, 3.2, 2))


# Change l'objet en main : l'ancien s'efface en lumière, le nouveau se matérialise.
func hold(item: Dictionary) -> void:
    if held == item and _item_mesh.mesh:
        return
    if _item_mesh.mesh and is_inside_tree():
        _ghost.transform = _item.transform
        for k in 2:
            var node: MeshInstance3D = _ghost.get_child(k)
            node.mesh = [_item_mesh, _item_part][k].mesh
            node.position = [_item_mesh, _item_part][k].position
            node.material_override = _glow
        _ghost_time = 0.16
    held = item
    if item.is_empty():
        _item_mesh.mesh = null
        _item_part.mesh = null
        return
    var meshes: Array = Items.mesh_of(item)
    _item_mesh.mesh = meshes[0]
    _item_part.mesh = meshes[1]
    _item_part.position = Vector3.ZERO
    _glow.set_shader_parameter("tint", (Items.RARITY[item["rarity"]]["color"] as Color).lerp(Color(1.0, 0.85, 0.5), 0.35))
    _draw = 0.0
    _draw_time = DRAW.get(item["id"], 0.45)
    _cycle = 1.0


func fire() -> void:
    if held.get("type", "") == "arme":
        _kick = Items.WEAPONS[held["id"]]["kick"]
        _cycle = 0.0
        _draw = 1.0


# Le corps encaisse un coup venu de « from » (repère du monde).
func flinch(from: Vector3) -> void:
    _hurt = (global_basis.inverse() * (global_position - from)).normalized()


func muzzle() -> Vector3:
    if held.get("type", "") == "arme":
        return _item.global_transform * (Items.WEAPONS[held["id"]]["muzzle"] as Vector3)
    return _item.global_position


func left_hand() -> Vector3:
    return _launcher.global_transform * Vector3(0, 0, -0.18)


# Accroche un objet à un os (reliques portées).
func attach(node: Node3D, bone: int, local := Transform3D.IDENTITY) -> void:
    _skeleton.add_child(node)
    _gear.append({"node": node, "bone": bone, "local": local})


func strip() -> void:
    for part in _gear:
        part["node"].queue_free()
    _gear.clear()


# Remplace la matière de tout le corps (invisibilité, rappel) ; null pour revenir à la normale.
func cloak(mat: Material) -> void:
    _cloak = mat
    var list: Array = [_body, _item_mesh, _item_part, _launcher]
    for part in _gear:
        list.append(part["node"])
        list.append_array(part["node"].find_children("*", "MeshInstance3D", true, false))
    for node: Node in list:
        if node is MeshInstance3D:
            node.material_override = mat
            node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mat else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _set_rot(i: int, euler: Vector3, k: float) -> void:
    _rot[i] = _rot[i].slerp(Quaternion.from_euler(euler), k)


func _pace(speed: float, column: int) -> float:
    for i in range(1, GAITS.size()):
        if speed <= GAITS[i][0]:
            return lerpf(GAITS[i - 1][column], GAITS[i][column], (speed - GAITS[i - 1][0]) / (GAITS[i][0] - GAITS[i - 1][0]))
    return GAITS[-1][column]


func update(delta: float) -> void:
    _time += delta
    delta = minf(delta, 0.1)
    if carry != Vector3.ZERO:
        for i in 2:
            _plant[i] += carry
            _from[i] += carry
    var k := 1.0 - exp(-delta * 13.0)
    var flat := Vector3(move.x, 0, move.z)
    var speed := flat.length()
    glider.update(delta)
    _aim = lerpf(_aim, aiming, 1.0 - exp(-delta * 16.0))
    _run = lerpf(_run, sprint if on_floor else sprint * 0.6, 1.0 - exp(-delta * 8.0))
    _guard = lerpf(_guard, guard, 1.0 - exp(-delta * 14.0))
    _kick = lerpf(_kick, 0.0, 1.0 - exp(-delta * 11.0))
    _hurt = _hurt.lerp(Vector3.ZERO, 1.0 - exp(-delta * 9.0))
    _cycle = minf(1.0, _cycle + delta * 1.35)
    _push = _push.lerp(((flat - _flat) / maxf(delta, 0.004)).limit_length(30.0), 1.0 - exp(-delta * 9.0))
    _flat = flat
    _speed = lerpf(_speed, speed, 1.0 - exp(-delta * 14.0))
    if on_floor and not _was_floor:
        _dip_speed -= clampf(-_fall * 0.16, 0.5, 2.6)
    elif not on_floor and _was_floor and move.y > 2.0:
        _dip_speed += 0.9
    _fall = move.y if not on_floor else 0.0
    _was_floor = on_floor
    # Ressort amorti : la réception s'écrase puis se redresse
    _dip_speed += (-190.0 * _dip - 19.0 * _dip_speed) * delta
    _dip = clampf(_dip + _dip_speed * delta, -0.3, 0.07)
    _update_draw(delta)

    if emote != "":
        _emote(delta, k)
        return
    var ground := pose == "sol" and on_floor
    var kind := "marche" if ground else (pose if pose != "sol" else "saut")
    if kind != _last_pose:
        _last_pose = kind
        _settle = 0.0
        _planted = false
    _settle = minf(1.0, _settle + delta * 6.0)

    var hips := Vector3.ZERO
    var hip_rot := Vector3.ZERO
    var spine := Vector3.ZERO
    var chest := Vector3.ZERO
    var head := Vector3.ZERO
    var tilt := 0.0
    var hang := false
    var drag := clampf(speed / 9.0, 0.0, 1.0)
    var armed := _item_mesh.mesh != null and pose not in ["chute", "plane", "comete"]
    var long: bool = armed and held["type"] == "arme" and held["id"] != "pistolet"

    if ground:
        _walk(delta, speed)
        var moving := _gait
        var fast := smoothstep(2.0, 5.0, _speed)
        var duty := _pace(_speed, 2)
        var beat := TAU * (_phase - duty / 2.0)
        var angle := 0.0
        if moving > 0.05:
            # Le bassin s'oriente vers la course, le buste reste sur la cible
            angle = atan2(-_dir.x, -_dir.z)
            if absf(angle) > PI * 0.55:
                angle = wrapf(angle + PI, -PI, PI)
            angle = clampf(angle, -0.85, 0.85) * moving
        var twist := -cos(TAU * _phase) * lerpf(0.09, 0.2, _run) * moving
        var forward := -_dir.z * moving
        var lean := (lerpf(0.02, 0.13, fast) + _run * 0.2) * forward
        hips = Vector3(-cos(beat) * lerpf(0.028, 0.014, fast) * moving, -0.022 - 0.035 * moving * fast - 0.03 * _run - cos(beat * 2.0) * _pace(_speed, 4) * moving, 0)
        hips += Vector3(sin(_time * 0.7) * 0.012, sin(_time * 1.8) * 0.004, 0) * (1.0 - moving)
        hips.y += _dip
        hip_rot = Vector3(-lean * 0.45, angle + twist, -cos(beat) * lerpf(0.05, 0.075, fast) * moving)
        spine = Vector3(-lean * 0.4 + _dip * 0.9, -angle * 0.5 - twist * 0.9, cos(beat) * 0.05 * moving)
        chest = Vector3(-lean * 0.35 + sin(_time * 1.8) * 0.012, -angle * 0.5 - twist * lerpf(1.0, 0.3, _aim), cos(beat) * 0.03 * moving)
        head = Vector3(lean * 0.95 - _dip * 0.5, 0, 0)
        # Inertie : on se penche en démarrant, on se retient en freinant
        spine.x += clampf(_push.z * 0.006, -0.16, 0.16)
        hip_rot.z += clampf(-_push.x * 0.007, -0.16, 0.16)
        drag = clampf(speed / 8.0, 0.0, 1.15)
    else:
        var legs := [Vector3.ZERO, Vector3.ZERO]
        var knees := [0.06, 0.06]
        var feet := [0.0, 0.0]
        match pose:
            "chute":
                # Plongeon : corps à plat, bras écartés
                tilt = -1.15 - clampf(-move.z / 40.0, -0.3, 0.3)
                spine.x = 0.2
                head.x = 0.75
                for i in 2:
                    legs[i] = Vector3(-0.25 + sin(_time * 5.0 + i * 2.0) * 0.07, 0, (i * 2 - 1) * 0.28)
                    knees[i] = 0.75 + sin(_time * 4.0 + i) * 0.1
                    feet[i] = -0.6
                drag = 1.6
            "plane":
                hang = true
                tilt = clampf(move.z * 0.025, -0.35, 0.2)
                hip_rot.z = clampf(-move.x * 0.02, -0.25, 0.25)
                for i in 2:
                    legs[i] = Vector3(0.12 + sin(_time * 1.9 + i * 1.3) * 0.13, 0, (i * 2 - 1) * 0.05)
                    knees[i] = 0.4 + sin(_time * 1.6 + i * 2.0) * 0.16
                    feet[i] = -0.5
                drag = 0.7
            "ailes":
                tilt = clampf(move.z * 0.035, -0.5, 0.3)
                head.x = -tilt * 0.8
                hip_rot.z = clampf(-move.x * 0.03, -0.3, 0.3)
                for i in 2:
                    legs[i] = Vector3([0.45, -0.1][i] + sin(_time * 2.6 + i) * 0.08, 0, (i * 2 - 1) * 0.07)
                    knees[i] = [1.0, 0.45][i] + sin(_time * 2.2 + i * 2.0) * 0.1
                    feet[i] = -0.6
                drag = 0.9
            "comete":
                # Poing en avant, genou ramené : prêt à percuter le sol
                tilt = -0.55 if move.y < 0.0 else 0.15
                legs = [Vector3(1.25, 0, -0.1), Vector3(-0.3, 0, 0.12)]
                knees = [1.7, 0.7]
                feet = [-0.3, -0.7]
                head.x = 0.35
                drag = 1.7
            "grappin":
                tilt = -0.45
                legs = [Vector3(0.55, 0, -0.1), Vector3(-0.35, 0, 0.1)]
                knees = [1.3, 0.6]
                feet = [-0.5, -0.6]
                head.x = 0.35
                drag = 1.5
            _:
                # Saut : genoux ramenés en montant, jambes tendues vers le sol en retombant
                var rise := clampf(move.y / 8.0, -1.0, 1.0)
                var reach := maxf(0.0, -rise)
                legs = [Vector3(0.95 - reach * 0.35, 0, -0.07), Vector3(-0.2 + reach * 0.45, 0, 0.09)]
                knees = [1.35 - reach * 0.75, 0.95 - reach * 0.35]
                feet = [-0.35 + reach * 0.3, -0.7 + reach * 0.4]
                spine.x = -0.14 + reach * 0.06 - _run * 0.1
                hips.y = _dip
                drag = 1.0
        for i in 2:
            var t := 11 + i * 3
            _set_rot(t, legs[i], k)
            _set_rot(t + 1, Vector3(-knees[i], 0, 0), k)
            _set_rot(t + 2, Vector3(feet[i], 0, 0), k)

    if armed:
        # Épauler : le buste pivote, la tête reste droite
        var twist := (-0.62 if long else -0.2) * lerpf(0.5, 1.0, _aim) * (1.0 - _run * 0.7)
        chest.y += twist
        chest.x += pitch * 0.35 * _aim + _kick * 0.03
        spine.x += pitch * 0.2 * _aim
        head.y -= twist
        head.x += pitch * 0.4
        head.z = -0.1 * _aim if long else 0.0
    # Coup reçu : le buste part avec l'impact
    chest += Vector3(_hurt.z * 0.3, _hurt.x * 0.35, -_hurt.x * 0.18)
    head.x += _hurt.z * 0.2

    _tilt = lerpf(_tilt, tilt, 1.0 - exp(-delta * 7.0))
    _pivot.rotation.x = _tilt
    var quick := lerpf(k, 1.0, _settle) if ground else k
    _hips = _hips.lerp(hips, quick)
    _set_rot(0, hip_rot, quick)
    _set_rot(1, spine, quick)
    _set_rot(2, chest, quick)
    _set_rot(3, head * 0.4, k)
    _set_rot(4, head * 0.6, k)
    _cloth(delta, drag)
    _forward()
    if ground:
        for i in 2:
            _leg(i, quick)
        _forward()

    if hang:
        var grip := _skeleton.global_transform.affine_inverse() * glider.global_transform
        for i in 2:
            _arm(i, grip * Vector3((i * 2 - 1) * 0.2, 0.0, 0.0), Vector3((i * 2 - 1), 0.2, 0.6), k)
    elif pose == "chute":
        for i in 2:
            var s := i * 2 - 1
            _arm(i, _global[2] * Vector3(s * 0.62, 0.22 + sin(_time * 6.0 + i) * 0.03, -0.12), Vector3(0, -0.3, 1), k)
    elif pose == "comete":
        _arm(1, _global[2] * (Vector3(0.2, -0.05, -0.5) if move.y < 0.0 else Vector3(0.3, 0.5, 0.05)), Vector3(0.6, 0.2, 0.6), k)
        _arm(0, _global[2] * Vector3(-0.5, 0.1, 0.28), Vector3(-0.5, -0.3, 1), k)
    elif armed:
        _hold_item(k, long)
    else:
        for i in 2:
            _arm(i, _global[2] * _swing(i), Vector3((i * 2 - 1) * 0.35, -0.2, 1), k)
    _launcher.visible = pose == "grappin"
    _item.visible = armed
    _apply()


# Bras libre qui balance à l'opposé des jambes, coude plié quand on court.
func _swing(i: int) -> Vector3:
    var s := i * 2 - 1
    var a := cos(TAU * _phase) * s * _gait
    var fast := smoothstep(2.0, 6.5, _speed) * _gait
    var ahead := maxf(0.0, a)
    var back := maxf(0.0, -a)
    return Vector3(s * (0.25 - ahead * 0.13 * fast), -0.3 + fast * 0.16 + ahead * lerpf(0.05, 0.24, fast) + back * 0.03, -0.04 - fast * 0.1 - ahead * lerpf(0.16, 0.26, fast) + back * lerpf(0.14, 0.34, fast))


# ---------- Jambes ----------

func _walk(delta: float, speed: float) -> void:
    var here := global_transform
    var turn := here.basis.get_euler().y
    if not _planted:
        # On reprend contact : les pieds partent de là où ils sont
        _planted = true
        for i in 2:
            var at: Vector3 = _foot[i] if _gait > 0.5 else REST[i]
            _plant[i] = here * Vector3(at.x, 0, at.z)
            _plant_yaw[i] = turn + REST_YAW[i]
            _stepping[i] = 1.0
    if speed > 0.3:
        var wanted := Vector3(move.x, 0, move.z) / speed
        _dir = wanted if _gait < 0.05 or _dir.dot(wanted) < -0.7 else _dir.lerp(wanted, 1.0 - exp(-delta * 12.0)).normalized()
        if _gait < 0.02:
            _phase = 0.0 if _phase - floorf(_phase) < 0.5 else 0.5
    _gait = move_toward(_gait, 1.0 if speed > 0.35 else 0.0, delta * 7.0)
    var pace := maxf(_speed, 0.6)
    var stride := _pace(pace, 1)
    var duty := _pace(pace, 2)
    var lift := _pace(pace, 3)
    var fast := smoothstep(2.0, 5.5, pace)
    var before := _phase
    if speed > 0.3:
        _phase += delta * speed / stride
    var ahead := -_dir.z
    for i in 2:
        # Allure : le pied au sol recule exactement à la vitesse du corps
        var side := (i * 2 - 1) * lerpf(0.105, 0.06, fast)
        var p := fposmod(_phase + 0.5 * i, 1.0)
        if floorf(_phase + 0.5 * i) > floorf(before + 0.5 * i) and _gait > 0.5:
            steps += 1
            step_at = here * Vector3(side, 0, 0)
        var travel := duty * stride
        var front := travel * lerpf(0.5, 0.4, fast)
        var along := 0.0
        var high := ANKLE
        var toe := 0.0
        var strike := lerpf(0.3, 0.12, fast) * maxf(0.0, ahead)
        var off := lerpf(0.6, 0.95, fast) * maxf(0.15, ahead)
        if p < duty:
            var s := p / duty
            along = front - s * travel
            toe = strike * (1.0 - smoothstep(0.0, 0.22, s)) - off * smoothstep(0.52, 1.0, s)
            high += sin(maxf(0.0, -toe)) * 0.135
        else:
            var q := (p - duty) / (1.0 - duty)
            along = lerpf(front - travel, front, q * q * (3.0 - 2.0 * q))
            toe = lerpf(-off - 0.3 * fast * sin(PI * minf(1.0, q * 2.0)), strike, smoothstep(0.3, 0.95, q))
            high += sin(off) * 0.135 * pow(1.0 - q, 2.0) + lift * sin(PI * pow(q, 0.8))
        var gait := Vector3(side, 0, 0) + _dir * along
        var hip_yaw := _rot[0].get_euler().y
        # Arrêt : pieds plantés dans le monde, et un vrai pas si le corps s'est trop déplacé
        var stand := _stand(i, delta, here, turn)
        var place := Vector3(stand.x, 0, stand.z).lerp(gait, _gait)
        var up := lerpf(stand.y, high, _gait)
        if slope.y > 0.5:
            up += clampf(-(slope.x * place.x + slope.z * place.z) / slope.y, -0.35, 0.35)
        _foot[i] = Vector3(place.x, up, place.z)
        _foot_pitch[i] = lerpf(-0.5 * sin(PI * _stepping[i]) if _stepping[i] < 1.0 else 0.0, toe, _gait)
        _foot_yaw[i] = lerp_angle(wrapf(_plant_yaw[i] - turn, -PI, PI), hip_yaw + (i * 2 - 1) * -0.07, _gait)
        if _gait > 0.6:
            _plant[i] = here * Vector3(gait.x, 0, gait.z)
            _plant_yaw[i] = turn + _foot_yaw[i]


func _stand(i: int, delta: float, here: Transform3D, turn: float) -> Vector3:
    var rest := here * (REST[i] as Vector3)
    var yaw: float = turn + REST_YAW[i]
    if _stepping[i] >= 1.0:
        var gap := Vector2(_plant[i].x - rest.x, _plant[i].z - rest.z).length()
        var other: float = _stepping[1 - i]
        if _gait < 0.5 and other >= 1.0 and (gap > 0.17 or absf(wrapf(_plant_yaw[i] - yaw, -PI, PI)) > 0.55):
            _stepping[i] = 0.0
            _from[i] = _plant[i]
            _from_yaw[i] = _plant_yaw[i]
    var up := ANKLE
    if _stepping[i] < 1.0:
        _stepping[i] = minf(1.0, _stepping[i] + delta * 4.6)
        var t := smoothstep(0.0, 1.0, _stepping[i])
        _plant[i] = _from[i].lerp(rest, t)
        _plant_yaw[i] = lerp_angle(_from_yaw[i], yaw, t)
        up += sin(PI * _stepping[i]) * 0.09
    var local := here.affine_inverse() * _plant[i]
    return Vector3(local.x, up, local.z)


# Pose le pied à l'endroit voulu, genou vers l'avant.
func _leg(i: int, k: float) -> void:
    var t := 11 + i * 3
    var start: Vector3 = _global[0] * (Skins.BONES[t][2] - Skins.BONES[0][2])
    var facing := Basis(Vector3.UP, _foot_yaw[i])
    var offset := _foot[i] - start
    var length := clampf(offset.length(), 0.25, THIGH + SHIN - 0.006)
    var dir := offset.normalized()
    var hip := _global[0].basis
    var pole := (facing * Vector3.FORWARD + hip * Vector3.FORWARD * 1.4 + hip * Vector3((i * 2 - 1) * 0.12, 0, 0)).normalized()
    var bend := (pole - dir * pole.dot(dir)).normalized()
    var c := clampf((THIGH * THIGH + length * length - SHIN * SHIN) / (2.0 * THIGH * length), -1.0, 1.0)
    var knee := start + dir * THIGH * c + bend * THIGH * sqrt(1.0 - c * c)
    var x := dir.cross(bend)
    var upper := _bone_basis(start, knee, x)
    var lower := _bone_basis(knee, start + dir * length, x)
    var foot := facing * Basis(Vector3.RIGHT, _foot_pitch[i])
    if slope.y > 0.5 and _foot[i].y < 0.35:
        foot = Basis(Quaternion(Vector3.UP, slope.slerp(Vector3.UP, 0.25).normalized())) * foot
    _rot[t] = _rot[t].slerp((hip.inverse() * upper).get_rotation_quaternion(), k)
    _rot[t + 1] = _rot[t + 1].slerp((upper.inverse() * lower).get_rotation_quaternion(), k)
    _rot[t + 2] = _rot[t + 2].slerp((lower.inverse() * foot).get_rotation_quaternion(), k)


# ---------- Mains et objet tenu ----------

func _update_draw(delta: float) -> void:
    if _draw < 1.0:
        var before := _draw
        _draw = minf(1.0, _draw + delta / _draw_time)
        if before < 0.78 and _draw >= 0.78 and held.get("id", "") in ["pompe", "sniper"]:
            _cycle = 0.2       # un coup de pompe ou de culasse pour finir le geste
        _glow.set_shader_parameter("force", 1.0 - smoothstep(0.25, 1.0, _draw))
        for node: MeshInstance3D in [_item_mesh, _item_part]:
            node.material_overlay = _glow if _draw < 1.0 else null
    _ghost.visible = _ghost_time > 0.0 and _cloak == null
    if _ghost.visible:
        _ghost_time -= delta
        _ghost.scale = Vector3.ONE * clampf(_ghost_time / 0.16, 0.02, 1.0)


# D'où sort l'objet : par-dessus l'épaule pour une arme longue, de la hanche pour le reste.
func _draw_path(target: Transform3D, long: bool) -> Transform3D:
    var t := _draw
    var ease := 1.0 - pow(1.0 - clampf((t - 0.12) / 0.88, 0.0, 1.0), 2.6)
    var a: Transform3D
    var b: Transform3D
    if long:
        a = Transform3D(Basis(Vector3.BACK, 0.35) * Basis(Vector3.RIGHT, 2.25), Vector3(0.24, 1.44, 0.2))
        b = Transform3D(Basis(Vector3.BACK, -0.25) * Basis(Vector3.RIGHT, 1.15), Vector3(0.3, 1.66, -0.12))
    elif held["type"] == "arme":
        # Pistolet : dégainé à la hanche, un tour autour du doigt
        a = Transform3D(Basis(Vector3.RIGHT, -1.4), Vector3(0.27, 0.98, 0.04))
        b = Transform3D(Basis(Vector3.RIGHT, -1.4 + TAU * minf(1.0, ease * 1.25)), Vector3(0.24, 1.08, -0.24))
    else:
        # Soin : lancé d'une main, rattrapé devant soi
        a = Transform3D(Basis(Vector3.BACK, -0.6), Vector3(0.24, 1.0, 0.0))
        b = Transform3D(Basis(Vector3.RIGHT, TAU * ease), Vector3(0.16, 1.62, -0.36))
    var first := a.interpolate_with(b, minf(1.0, ease * 2.0))
    var path := first.interpolate_with(target, smoothstep(0.0, 1.0, clampf(ease * 1.7 - 0.7, 0.0, 1.0)))
    return Transform3D(path.basis.orthonormalized() * Basis.from_scale(Vector3.ONE * clampf(0.05 + smoothstep(0.0, 0.45, t), 0.05, 1.0)), path.origin)


# Position de l'arme dans le repère du personnage, puis mains dessus.
func _hold_item(k: float, long: bool) -> void:
    var chest_y := _global[2].origin.y
    var target := Transform3D.IDENTITY
    var fore := Vector3(-0.1, -0.05, 0.02) if held["id"] == "gros" else Vector3(-0.066, -0.03, 0.02)
    var beat := TAU * _phase
    var swing := cos(beat) * _gait
    var amount := _gait * clampf(_speed / 5.5, 0.2, 1.0)
    var busy := maxf(_aim, 1.0 if reload >= 0.0 else 0.0)
    var rush := _run * (1.0 - busy)
    if held["type"] == "arme":
        var stats: Dictionary = Items.WEAPONS[held["id"]]
        fore = stats["fore"]
        # Balancement en huit, au rythme des pas
        var bob := Vector3(sin(beat) * 0.016, absf(cos(beat)) * 0.02 - 0.01, cos(beat) * 0.008) * amount
        var shoulder := Vector3(0.12, chest_y + 0.17, -0.02)
        var up_basis := Basis(Vector3.RIGHT, pitch + _kick * 0.09)
        var high := Transform3D(up_basis, shoulder + bob * 0.3 + up_basis * (Vector3(0, -0.06, -0.3 + _kick * 0.05) if long else Vector3(-0.09, -0.04, -0.46 + _kick * 0.05)))
        var low_basis := Basis(Vector3.UP, 0.62 + swing * 0.07 * amount) * Basis(Vector3.RIGHT, (-0.3 if long else -0.42) + sin(beat * 2.0) * 0.03 * amount) * Basis(Vector3.BACK, 0.12)
        var low := Transform3D(low_basis, Vector3(0.15 if long else 0.11, chest_y - (0.13 if long else 0.08), -0.25) + bob)
        if rush > 0.01:
            if long:
                # Course : arme en travers du buste, canon levé, qui suit les épaules
                var carry := Basis(Vector3.UP, 0.95 - swing * 0.2) * Basis(Vector3.RIGHT, 0.5 + absf(swing) * 0.08) * Basis(Vector3.BACK, -0.2)
                low = low.interpolate_with(Transform3D(carry, Vector3(0.17 + swing * 0.05, chest_y - 0.1 + absf(sin(beat)) * 0.035, -0.23 + swing * 0.05)), rush)
            else:
                var hand := _global[2] * _swing(1)
                low = low.interpolate_with(Transform3D(Basis(Vector3.RIGHT, 0.5 - swing * 0.5), hand + Vector3(0, 0.03, -0.03)), rush)
        target = low.interpolate_with(high, _aim)
        if reload >= 0.0:
            # Recharge : l'arme s'incline, la main gauche va au chargeur et revient
            var tilt := smoothstep(0.0, 0.15, reload) * (1.0 - smoothstep(0.85, 1.0, reload))
            target.basis = target.basis * Basis(Vector3.BACK, tilt * 0.55) * Basis(Vector3.RIGHT, tilt * 0.22)
            var away := sin(clampf((reload - 0.15) / 0.6, 0.0, 1.0) * PI)
            var mag := Vector3(0, -0.12, -0.13) if held["id"] != "pistolet" else Vector3(0, -0.12, 0.05)
            fore = fore.lerp(mag, tilt) + Vector3(-0.1, -0.22, 0.12) * away
            if held["id"] != "pompe":
                _item_part.position = Vector3(-0.1, -0.24, 0.1) * away if held["id"] == "assaut" else Vector3.ZERO
        else:
            var slide := sin(clampf((_cycle - 0.25) / 0.6, 0.0, 1.0) * PI)
            match held["id"]:
                "pompe":
                    _item_part.position.z = slide * 0.1
                    fore.z += slide * 0.1
                "sniper":
                    _item_part.position.z = slide * 0.09
                "pistolet":
                    _item_part.position.z = _kick * 0.07
                _:
                    _item_part.position = Vector3.ZERO
    else:
        var drink := clampf(using * 4.0, 0.0, 1.0) if using >= 0.0 else 0.0
        if held["id"] == "kit":
            fore = Vector3(-0.18, 0.0, 0.0)
        var idle := Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.06, chest_y - 0.1, -0.3))
        if rush > 0.01:
            idle.origin = idle.origin.lerp(_global[2] * _swing(1) + Vector3(0, 0.02, -0.05), rush)
        var up := Transform3D(Basis(Vector3.RIGHT, 0.95 + sin(_time * 9.0) * 0.05), Vector3(0.03, chest_y + 0.27, -0.23))
        if held["id"] == "kit":
            up = Transform3D(Basis(Vector3.UP, sin(_time * 7.0) * 0.12) * Basis(Vector3.RIGHT, 0.4), Vector3(0.0, chest_y + 0.02, -0.29))
        target = idle.interpolate_with(up, drink)
    var item_xf := _item.transform.interpolate_with(target, k if _aim < 0.98 else 1.0)
    if _draw < 1.0:
        item_xf = _draw_path(target, long)
    elif _item.transform.basis.x.length_squared() < 0.9:
        item_xf = target
    _item.transform = item_xf
    var grip := item_xf.orthonormalized()
    var right: Vector3 = grip * (Vector3(0, -0.035, 0.035) if held["type"] == "arme" else {"kit": Vector3(0.18, -0.02, 0.02), "gros": Vector3(0.1, -0.05, 0.04), "mini": Vector3(0.066, -0.03, 0.03)}[held["id"]])
    _arm(1, right, Vector3(0.75, -0.9, 0.35), 1.0 if _settle >= 1.0 else k)
    # Main gauche : sur l'arme, sauf si elle court, lève un bouclier ou attend l'arme
    var free := maxf(_guard, (1.0 - smoothstep(0.45, 0.85, _draw)))
    if not long:
        free = maxf(free, rush)
    if pose == "grappin":
        var reach := _global[2] * Vector3(-0.16, 0.6, -0.4)
        _arm(0, reach, Vector3(-1, 0, 0.3), k)
        var dir := (reach - _global[5].origin).normalized()
        _launcher.transform = Transform3D(Basis.looking_at(dir, Vector3.RIGHT), reach + dir * 0.05)
        return
    var spot := grip * fore
    var pole := Vector3(-0.8, -0.9, 0.1)
    if free > 0.01:
        var idle_hand := (_global[2] * _swing(0)).lerp(Vector3(-0.17, chest_y + 0.12 + pitch * 0.25, -0.44), _guard)
        spot = spot.lerp(idle_hand, free)
        pole = pole.lerp(Vector3(-0.9, -0.35, 0.5), free)
    _arm(0, spot, pole, 1.0 if _settle >= 1.0 else k)


# Cinématique inverse à deux os pour poser la main exactement à l'endroit voulu.
func _arm(side: int, target: Vector3, pole: Vector3, k: float) -> void:
    var u := 5 + side * 3
    var parent := _global[2]
    var start: Vector3 = parent * (Skins.BONES[u][2] - Skins.BONES[2][2])
    var offset := target - start
    var length := clampf(offset.length(), 0.12, UPPER + LOWER - 0.004)
    var dir := offset.normalized()
    var bend := (pole - dir * pole.dot(dir)).normalized()
    var c := clampf((UPPER * UPPER + length * length - LOWER * LOWER) / (2.0 * UPPER * length), -1.0, 1.0)
    var elbow := start + dir * UPPER * c + bend * UPPER * sqrt(1.0 - c * c)
    var x := bend.cross(dir)
    var upper := _bone_basis(start, elbow, x)
    var lower := _bone_basis(elbow, start + dir * length, x)
    _rot[u] = _rot[u].slerp((parent.basis.inverse() * upper).get_rotation_quaternion(), k)
    _rot[u + 1] = _rot[u + 1].slerp((upper.inverse() * lower).get_rotation_quaternion(), k)
    _rot[u + 2] = Quaternion.IDENTITY


func _bone_basis(from: Vector3, to: Vector3, x: Vector3) -> Basis:
    var y := (from - to).normalized()
    var side := (x - y * x.dot(y)).normalized()
    return Basis(side, y, side.cross(y))


func _cloth(delta: float, drag: float) -> void:
    _lean = _lean.lerp(Vector3(drag, clampf(-move.y * 0.06, -0.3, 1.2), clampf(move.x * 0.05, -0.4, 0.4)), 1.0 - exp(-delta * 5.0))
    var wave := 0.05 + _lean.x * 0.09
    var lift := _lean.x * 0.42 + maxf(0.0, _lean.y) * 0.5
    for i in 3:
        var swing := sin(_time * (3.0 + _lean.x * 5.0) - i * 1.1) * wave
        _rot[17 + i] = Quaternion.from_euler(Vector3(-(lift + 0.05) * (1.0 if i == 0 else 0.35) - swing, 0, _lean.z * 0.3))
    for i in 2:
        var swing := sin(_time * (3.4 + _lean.x * 6.0) - i * 1.3) * (0.06 + _lean.x * 0.12)
        _rot[20 + i] = Quaternion.from_euler(Vector3(-lift * 0.8 - swing, 0, swing * 0.8 + _lean.z * 0.5))


func _forward() -> void:
    for i in Skins.BONES.size():
        var parent: int = Skins.BONES[i][1]
        var origin: Vector3 = Skins.BONES[i][2]
        if parent < 0:
            _global[i] = Transform3D(Basis(_rot[i]), origin + _hips)
        else:
            _global[i] = _global[parent] * Transform3D(Basis(_rot[i]), origin - Skins.BONES[parent][2])


func _apply() -> void:
    _skeleton.set_bone_pose_position(0, Skins.BONES[0][2] + _hips)
    for i in _rot.size():
        _skeleton.set_bone_pose_rotation(i, _rot[i])
    if not _gear.is_empty():
        _forward()
        for part in _gear:
            part["node"].transform = _global[part["bone"]] * (part["local"] as Transform3D)


func _emote(delta: float, k: float) -> void:
    _launcher.visible = false
    _item.visible = false
    _ghost.visible = false
    _planted = false
    _gait = 0.0
    _last_pose = "danse"
    _tilt = lerpf(_tilt, 0.0, k)
    _pivot.rotation.x = _tilt
    var beat := _time * 7.4
    var s := sin(beat)
    var c := cos(beat)
    var hands := [Vector3.ZERO, Vector3.ZERO]
    var poles := [Vector3(-1.0, -0.3, 0.5), Vector3(1.0, -0.3, 0.5)]
    var feet := [Vector3(-0.15, ANKLE, 0.0), Vector3(0.15, ANKLE, 0.0)]
    var yaws := [0.2, -0.2]
    var toes := [0.0, 0.0]
    var head := Vector3.ZERO
    match emote:
        "groove":
            # Pas chassés : le poids passe d'un pied à l'autre, l'autre talon décolle
            _hips = _hips.lerp(Vector3(s * 0.1, -0.085 + absf(c) * 0.045, 0), k)
            _set_rot(0, Vector3(0, s * 0.35, s * 0.1), k)
            _set_rot(1, Vector3(-0.06, -s * 0.25, -s * 0.12), k)
            _set_rot(2, Vector3(0.05, -s * 0.35, -s * 0.12), k)
            for i in 2:
                var side := i * 2 - 1
                var loose := maxf(0.0, -side * s)
                feet[i] = Vector3(side * 0.19, ANKLE + loose * 0.09, -0.03 - loose * 0.06)
                toes[i] = -loose * 0.7
                hands[i] = Vector3(side * (0.2 + 0.12 * s * side), 0.06 + side * c * 0.2, -0.34 - 0.08 * s)
            head = Vector3(s * 0.08, 0, s * 0.08)
        "vague":
            # Une vague qui traverse les bras, d'une main à l'autre
            var roll := _time * 4.2
            _hips = _hips.lerp(Vector3(sin(roll) * 0.05, -0.05 + sin(roll * 2.0) * 0.02, 0), k)
            _set_rot(0, Vector3(0, 0, sin(roll) * 0.07), k)
            _set_rot(1, Vector3(0.03, sin(roll) * 0.1, -sin(roll) * 0.1), k)
            _set_rot(2, Vector3(0.03, sin(roll) * 0.12, -sin(roll + 0.6) * 0.14), k)
            for i in 2:
                var side := i * 2 - 1
                feet[i] = Vector3(side * 0.17, ANKLE + maxf(0.0, sin(roll) * -side) * 0.04, 0)
                hands[i] = Vector3(side * 0.6, 0.18 + sin(roll - side * 1.5) * 0.24, -0.08)
                poles[i] = Vector3(0, -cos(roll - side * 0.9) - 0.3, 0.6)
            head = Vector3(0, sin(roll) * 0.35, 0)
        "victoire":
            # Sauts, poings levés
            var jump := absf(sin(beat * 0.5))
            _hips = _hips.lerp(Vector3(0, jump * 0.27 - 0.1, 0), k)
            _set_rot(0, Vector3(0, sin(beat * 0.25) * 0.5, 0), k)
            _set_rot(1, Vector3(0.1 * jump, 0, 0), k)
            _set_rot(2, Vector3(0.12 * jump, 0, s * 0.05), k)
            for i in 2:
                var side := i * 2 - 1
                feet[i] = Vector3(side * 0.16, ANKLE + maxf(0.0, jump * 0.34 - 0.08), 0.05 * jump)
                toes[i] = -0.6 * jump
                hands[i] = Vector3(side * (0.27 + 0.05 * s), 0.52 + 0.1 * sin(beat + i * PI), -0.08)
            head.x = 0.12
        _:
            # Pose du lobby : appui sur une jambe, main sur la hanche, l'autre bras détendu
            var breath := sin(_time * 1.8)
            _hips = _hips.lerp(Vector3(0.035 + sin(_time * 0.8) * 0.008, -0.022 + breath * 0.003, 0), k)
            _set_rot(0, Vector3(0, 0.14, -0.07), k)
            _set_rot(1, Vector3(0.02, -0.06, 0.07), k)
            _set_rot(2, Vector3(0.04 + breath * 0.014, -0.08, 0.05), k)
            feet = [Vector3(-0.17, ANKLE, -0.13), Vector3(0.11, ANKLE, 0.05)]
            yaws = [0.42, -0.22]
            hands = [Vector3(-0.27, -0.24 + breath * 0.006, -0.02), Vector3(0.27, -0.33 + breath * 0.004, -0.04)]
            poles = [Vector3(-1.0, 0.1, 0.55), Vector3(0.5, 0.0, 1.0)]
            var look := sin(_time * 0.55) * 0.2 + sin(_time * 0.23) * 0.12
            head = Vector3(0.02 + sin(_time * 0.4) * 0.03, look, 0.05)
    _set_rot(3, head * 0.4, k)
    _set_rot(4, head * 0.6, k)
    _cloth(delta, 0.25 if emote == "pose" else 0.7)
    _forward()
    for i in 2:
        _foot[i] = feet[i]
        _foot_yaw[i] = yaws[i]
        _foot_pitch[i] = toes[i]
        _leg(i, k)
    _forward()
    for i in 2:
        _arm(i, _global[2] * hands[i], poles[i], k)
    _apply()
