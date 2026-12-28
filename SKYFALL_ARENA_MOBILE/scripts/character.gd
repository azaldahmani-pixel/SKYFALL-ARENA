extends Node3D
# Personnage animé : squelette, mains posées sur l'arme, course, chute, planeur, grappin, danses.

const Kit := preload("res://scripts/kit.gd")
const Skins := preload("res://scripts/skins.gd")
const Items := preload("res://scripts/items.gd")
const Gliders := preload("res://scripts/gliders.gd")

const UPPER := 0.27
const LOWER := 0.25

# État fourni par le combattant à chaque image
var move := Vector3.ZERO      # vitesse dans le repère du personnage
var on_floor := true
var pose := "sol"             # sol, chute, plane, grappin
var pitch := 0.0
var aiming := 0.0             # 1 = arme épaulée
var reload := -1.0            # avancement 0..1, -1 = non
var using := -1.0             # avancement d'un soin
var emote := ""

var skin_id := ""
var glider: Gliders
var held := {}

var _skeleton := Skeleton3D.new()
var _body := MeshInstance3D.new()
var _pivot := Node3D.new()
var _item := Node3D.new()
var _item_mesh := MeshInstance3D.new()
var _item_part := MeshInstance3D.new()
var _launcher := MeshInstance3D.new()
var _rot: Array[Quaternion] = []
var _global: Array[Transform3D] = []
var _hips := Vector3.ZERO
var _phase := 0.0
var _time := randf() * 10.0
var _aim := 0.0
var _kick := 0.0
var _cycle := 1.0
var _land := 0.0
var _was_floor := true
var _lean := Vector3.ZERO
var _tilt := 0.0

static var _launcher_mesh: ArrayMesh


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
        _global.append(Transform3D.IDENTITY)
    _skeleton.add_child(_body)
    _skeleton.add_child(_item)
    _item.add_child(_item_mesh)
    _item.add_child(_item_part)
    _skeleton.add_child(_launcher)
    if _launcher_mesh == null:
        var kit := Kit.new()
        var cyan := Color(0.2, 0.95, 1.0)
        kit.lathe(Vector3(0, 0, 0.1), Vector3.FORWARD, [[0, 0.0], [0, 0.035], [0.05, 0.042], [0.16, 0.042], [0.18, 0.034], [0.26, 0.03], [0.26, 0.018]], Color(0.2, 0.24, 0.34), 14, Kit.METAL)
        kit.lathe(Vector3(0, 0, 0.0), Vector3.FORWARD, [[0, 0.043], [0.02, 0.043]], cyan, 14, Kit.GLOW)
        for k in 3:
            var a := k * TAU / 3.0
            var d := Vector3(cos(a), sin(a), 0)
            kit.tube([Vector3(0, 0, -0.15) + d * 0.012, Vector3(0, 0, -0.24) + d * 0.045, Vector3(0, 0, -0.2) + d * 0.075], [0.008, 0.008, 0.002], Color(0.8, 0.85, 0.95), 6, Kit.METAL)
        _launcher_mesh = kit.commit()
    _launcher.mesh = _launcher_mesh
    _launcher.visible = false
    glider = Gliders.new()
    add_child(glider)
    glider.position = Vector3(0, 2.0, -0.05)


func set_skin(id: String) -> void:
    skin_id = id
    _body.mesh = Skins.mesh_of(id)
    _body.skin = _skeleton.create_skin_from_rest_transforms()
    _body.skeleton = NodePath("..")
    # Boîte englobante large : évite que le corps disparaisse quand il s'étire
    _body.custom_aabb = AABB(Vector3(-1, -0.6, -1), Vector3(2, 3.2, 2))


func hold(item: Dictionary) -> void:
    if held == item and _item_mesh.mesh:
        return
    held = item
    if item.is_empty():
        _item_mesh.mesh = null
        _item_part.mesh = null
        return
    var meshes: Array = Items.mesh_of(item)
    _item_mesh.mesh = meshes[0]
    _item_part.mesh = meshes[1]
    _kick = 0.35


func fire() -> void:
    if held.get("type", "") == "arme":
        _kick = Items.WEAPONS[held["id"]]["kick"]
        _cycle = 0.0


func muzzle() -> Vector3:
    if held.get("type", "") == "arme":
        return _item.global_transform * (Items.WEAPONS[held["id"]]["muzzle"] as Vector3)
    return _item.global_position


func left_hand() -> Vector3:
    return _launcher.global_transform * Vector3(0, 0, -0.18)


func _set_rot(i: int, euler: Vector3, k: float) -> void:
    _rot[i] = _rot[i].slerp(Quaternion.from_euler(euler), k)


func update(delta: float) -> void:
    _time += delta
    var k := 1.0 - exp(-delta * 13.0)
    var speed := Vector2(move.x, move.z).length()
    glider.update(delta)
    _aim = lerpf(_aim, aiming, 1.0 - exp(-delta * 16.0))
    _kick = lerpf(_kick, 0.0, 1.0 - exp(-delta * 11.0))
    _cycle = minf(1.0, _cycle + delta * 1.35)
    if on_floor and not _was_floor:
        _land = 1.0
    _was_floor = on_floor
    _land = maxf(0.0, _land - delta * 4.5)

    var hips := Vector3.ZERO
    var hip_rot := Vector3.ZERO
    var spine := Vector3.ZERO
    var chest := Vector3.ZERO
    var head := Vector3.ZERO
    var legs := [Vector3.ZERO, Vector3.ZERO]
    var knees := [0.06, 0.06]
    var feet := [0.0, 0.0]
    var tilt := 0.0
    var hang := false
    var drag := clampf(speed / 9.0, 0.0, 1.0)

    if emote != "":
        _emote(delta, k)
        return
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
            for i in 2:
                legs[i] = Vector3(0.12 + sin(_time * 1.9 + i * 1.3) * 0.13, 0, (i * 2 - 1) * 0.05)
                knees[i] = 0.4 + sin(_time * 1.6 + i * 2.0) * 0.16
                feet[i] = -0.5
            drag = 0.7
        "grappin":
            tilt = -0.45
            legs = [Vector3(0.55, 0, -0.1), Vector3(-0.35, 0, 0.1)]
            knees = [1.3, 0.6]
            feet = [-0.5, -0.6]
            head.x = 0.35
            drag = 1.5
        _:
            if not on_floor:
                var rise := clampf(move.y / 8.0, -1.0, 1.0)
                legs = [Vector3(0.75 + rise * 0.2, 0, -0.06), Vector3(-0.12 - rise * 0.2, 0, 0.06)]
                knees = [1.15, 0.7]
                feet = [-0.35, -0.45]
                spine.x = -0.1
                drag = 1.0
            elif speed > 0.4:
                var amount := clampf(speed / 6.5, 0.35, 1.15)
                # Les jambes s'orientent vers la direction, le buste reste sur la cible
                var angle := atan2(-move.x, -move.z)
                var back := absf(angle) > PI * 0.6
                if back:
                    angle = wrapf(angle + PI, -PI, PI)
                angle = clampf(angle, -1.1, 1.1)
                _phase += delta * TAU * speed / 2.5 * (-1.0 if back else 1.0)
                hip_rot = Vector3(-0.08 * amount, angle, sin(_phase) * 0.06)
                spine = Vector3(-0.1 * amount, -angle * 0.5, -sin(_phase) * 0.05)
                chest = Vector3(0, -angle * 0.5 + sin(_phase) * 0.1 * (1.0 - _aim), 0)
                hips.y = -0.035 + absf(cos(_phase)) * 0.055 * amount
                for i in 2:
                    var p := _phase + PI * i
                    legs[i].x = 0.18 * amount + sin(p) * 0.72 * amount
                    knees[i] = 0.22 + maxf(0.0, cos(p)) * 1.35 * amount
                    feet[i] = -0.12 - sin(p + 0.6) * 0.32 * amount
            else:
                # Attente : respiration, appui sur les deux jambes
                var breath := sin(_time * 1.8)
                hips = Vector3(sin(_time * 0.7) * 0.008, -0.03 + breath * 0.004, 0)
                legs = [Vector3(0.2, 0.22, -0.1), Vector3(-0.1, -0.35, 0.1)]
                knees = [0.22, 0.16]
                feet = [0.02, -0.06]
                chest.x = breath * 0.012
            hips.y -= _land * 0.13
            legs[0].x += _land * 0.35
            legs[1].x += _land * 0.35
            knees[0] += _land * 0.75
            knees[1] += _land * 0.75
            feet[0] -= _land * 0.35
            feet[1] -= _land * 0.35

    var armed := not hang and pose != "chute" and _item_mesh.mesh != null
    var long: bool = armed and held["type"] == "arme" and held["id"] != "pistolet"
    if armed:
        # Épauler : le buste pivote, la tête reste droite
        var twist := (-0.62 if long else -0.2) * lerpf(0.55, 1.0, _aim)
        chest.y += twist
        chest.x += pitch * 0.35 * _aim
        spine.x += pitch * 0.2 * _aim
        head.y -= twist
        head.x += pitch * 0.4
        head.z = -0.1 * _aim if long else 0.0

    _tilt = lerpf(_tilt, tilt, 1.0 - exp(-delta * 7.0))
    _pivot.rotation.x = _tilt
    _hips = _hips.lerp(hips, k)
    _set_rot(0, hip_rot, k)
    _set_rot(1, spine, k)
    _set_rot(2, chest, k)
    _set_rot(3, head * 0.4, k)
    _set_rot(4, head * 0.6, k)
    for i in 2:
        var t := 11 + i * 3
        _set_rot(t, legs[i], k)
        _set_rot(t + 1, Vector3(-knees[i], 0, 0), k)
        _set_rot(t + 2, Vector3(feet[i], 0, 0), k)
    _cloth(delta, drag)
    _forward()

    if hang:
        var grip := _skeleton.global_transform.affine_inverse() * glider.global_transform
        for i in 2:
            _arm(i, grip * Vector3((i * 2 - 1) * 0.2, 0.0, 0.0), Vector3((i * 2 - 1), 0.2, 0.6), k)
    elif pose == "chute":
        for i in 2:
            var s := i * 2 - 1
            _arm(i, _global[2] * Vector3(s * 0.62, 0.22 + sin(_time * 6.0 + i) * 0.03, -0.12), Vector3(0, -0.3, 1), k)
    elif armed:
        _hold_item(k, long)
    else:
        for i in 2:
            var s := i * 2 - 1
            var swing := sin(_phase + PI * (1 - i)) * clampf(speed / 6.5, 0.0, 1.0)
            _arm(i, _global[2] * Vector3(s * 0.26, -0.26 + absf(swing) * 0.1, -0.05 - swing * 0.28), Vector3(s * 0.4, 0, 1), k)
    _launcher.visible = pose == "grappin"
    _item.visible = armed
    _apply()


# Position de l'arme dans le repère du personnage, puis mains dessus.
func _hold_item(k: float, long: bool) -> void:
    var chest_y := _global[2].origin.y
    var target := Transform3D.IDENTITY
    var fore := Vector3(-0.09, 0.02, 0.0)
    if held["type"] == "arme":
        var stats: Dictionary = Items.WEAPONS[held["id"]]
        fore = stats["fore"]
        var bob := Vector3(sin(_phase) * 0.012, absf(cos(_phase)) * 0.014, 0) * clampf(Vector2(move.x, move.z).length() / 6.0, 0.0, 1.0)
        var shoulder := Vector3(0.12, chest_y + 0.17, -0.02)
        var up_basis := Basis(Vector3.RIGHT, pitch + _kick * 0.09)
        var high := Transform3D(up_basis, shoulder + up_basis * (Vector3(0, -0.06, -0.3 + _kick * 0.05) if long else Vector3(-0.09, -0.04, -0.46 + _kick * 0.05)))
        var low_basis := Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.42) * Basis(Vector3.BACK, 0.12)
        var low := Transform3D(low_basis, Vector3(0.13 if long else 0.1, chest_y - 0.04, -0.27) + bob)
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
        var idle := Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.1, chest_y - 0.05, -0.3))
        var up := Transform3D(Basis(Vector3.RIGHT, 0.95 + sin(_time * 9.0) * 0.05), Vector3(0.03, chest_y + 0.27, -0.23))
        if held["id"] == "kit":
            up = Transform3D(Basis(Vector3.UP, sin(_time * 7.0) * 0.12) * Basis(Vector3.RIGHT, 0.4), Vector3(0.0, chest_y + 0.02, -0.29))
            fore = Vector3(-0.17, 0.0, 0.0)
        target = idle.interpolate_with(up, drink)
    var item_xf := _item.transform.interpolate_with(target, k if _aim < 0.98 else 1.0)
    _item.transform = item_xf
    var right := item_xf * (Vector3(0, -0.035, 0.035) if held["type"] == "arme" else Vector3(0.05 if held["id"] != "kit" else 0.17, -0.02, 0.02))
    _arm(1, right, Vector3(0.75, -0.9, 0.35), 1.0)
    if pose == "grappin":
        var reach := _global[2] * Vector3(-0.16, 0.6, -0.4)
        _arm(0, reach, Vector3(-1, 0, 0.3), k)
        var dir := (reach - _global[5].origin).normalized()
        _launcher.transform = Transform3D(Basis.looking_at(dir, Vector3.RIGHT), reach + dir * 0.05)
    else:
        _arm(0, item_xf * fore, Vector3(-0.8, -0.9, 0.1), 1.0)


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


func _emote(delta: float, k: float) -> void:
    _launcher.visible = false
    _item.visible = false
    _tilt = lerpf(_tilt, 0.0, k)
    _pivot.rotation.x = _tilt
    var beat := _time * 7.4
    var s := sin(beat)
    var c := cos(beat)
    var hands := [Vector3.ZERO, Vector3.ZERO]
    match emote:
        "groove":
            # Pas chassés, épaules et bras croisés en rythme
            _hips = _hips.lerp(Vector3(s * 0.07, -0.07 + absf(c) * 0.05, 0), k)
            _set_rot(0, Vector3(0, s * 0.35, s * 0.08), k)
            _set_rot(1, Vector3(-0.06, -s * 0.25, -s * 0.1), k)
            _set_rot(2, Vector3(0.05, -s * 0.35, -s * 0.12), k)
            for i in 2:
                var side := i * 2 - 1
                var bend := 0.35 + maxf(0.0, side * s) * 0.65
                _set_rot(11 + i * 3, Vector3(bend * 0.7, side * -0.2, side * 0.14 - s * 0.1), k)
                _set_rot(12 + i * 3, Vector3(-bend * 1.25, 0, 0), k)
                _set_rot(13 + i * 3, Vector3(bend * 0.5, 0, 0), k)
                hands[i] = Vector3(side * (0.2 + 0.12 * s * side), 0.06 + side * c * 0.2, -0.34 - 0.08 * s)
        "victoire":
            # Sauts, poings levés
            var jump := absf(sin(beat * 0.5))
            _hips = _hips.lerp(Vector3(0, jump * 0.24 - 0.07, 0), k)
            _set_rot(0, Vector3(0, sin(beat * 0.25) * 0.5, 0), k)
            _set_rot(1, Vector3(0.1 * jump, 0, 0), k)
            _set_rot(2, Vector3(0.12 * jump, 0, s * 0.05), k)
            for i in 2:
                var side := i * 2 - 1
                _set_rot(11 + i * 3, Vector3(0.4 * (1.0 - jump) + 0.15, 0, side * 0.12), k)
                _set_rot(12 + i * 3, Vector3(-0.85 * (1.0 - jump) - 0.3 * jump, 0, 0), k)
                _set_rot(13 + i * 3, Vector3(0.4 * (1.0 - jump) - 0.5 * jump, 0, 0), k)
                hands[i] = Vector3(side * (0.27 + 0.05 * s), 0.52 + 0.1 * sin(beat + i * PI), -0.08)
        _:
            # Pose du lobby : mains sur les hanches
            _hips = _hips.lerp(Vector3(0.018 + sin(_time * 0.8) * 0.006, -0.012 + sin(_time * 1.8) * 0.003, 0), k)
            _set_rot(0, Vector3(0, 0.12, -0.05), k)
            _set_rot(1, Vector3(0.01, -0.05, 0.05), k)
            _set_rot(2, Vector3(0.03 + sin(_time * 1.8) * 0.012, -0.07, 0.03), k)
            _set_rot(11, Vector3(0.1, 0.25, -0.09), k)
            _set_rot(12, Vector3(-0.13, 0, 0), k)
            _set_rot(13, Vector3(0.03, 0, 0), k)
            _set_rot(14, Vector3(0.0, -0.3, 0.13), k)
            _set_rot(15, Vector3(-0.04, 0, 0), k)
            _set_rot(16, Vector3(0.04, 0, 0), k)
            hands = [Vector3(-0.185, -0.235, -0.06), Vector3(0.215, -0.5 + 0.32, -0.2)]
            hands[1] = Vector3(0.27, -0.26, -0.06)
    var look := sin(_time * 0.55) * 0.18 if emote == "pose" else 0.0
    _set_rot(3, Vector3(0.02, look * 0.4, 0), k)
    _set_rot(4, Vector3(0.0 if emote != "groove" else s * 0.08, look * 0.6, 0.03), k)
    _cloth(delta, 0.25 if emote == "pose" else 0.7)
    _forward()
    for i in 2:
        var side := i * 2 - 1
        _arm(i, _global[2] * hands[i], Vector3(side * 1.0, -0.3, 0.5), k)
    _apply()
