extends "res://scripts/fighter.gd"
# Combattant commandé par un autre appareil : on affiche ce qu'il nous envoie.

const FLAGS := ["sol", "chute", "plane", "grappin", "baleine", "ailes", "comete"]

var _goal := Vector3.ZERO
var _speed := Vector3.ZERO
var _turn := 0.0
var _age := 0.0
var _floor := true
var _fresh := false


func setup(owner_game: Node3D, fighter_name: String, skin: String, glider: String, side: int) -> void:
    super(owner_game, fighter_name, skin, glider, side)
    simulated = false


func reset() -> void:
    super()
    _fresh = false


func grounded() -> bool:
    return _floor


func _physics_process(delta: float) -> void:
    _mark_step()
    if game.finished:
        emote = "groove"
    _alert = maxf(0.0, _alert - delta)
    if _fresh:
        # Estime la position actuelle, puis s'en rapproche en douceur
        _age += delta
        var target := _goal + _speed * minf(_age, 0.25)
        if global_position.distance_to(target) > 9.0:
            global_position = target
        else:
            global_position = global_position.lerp(target, 1.0 - exp(-delta * 14.0))
        rotation.y = lerp_angle(rotation.y, _turn, 1.0 - exp(-delta * 16.0))
        velocity = velocity.lerp(_speed, 1.0 - exp(-delta * 14.0))
    if state == "grappin":
        _hook_time += delta
    _animate(delta)


# Place le combattant sans attendre le réseau (départ de manche).
func put(at: Vector3, turn: float) -> void:
    global_position = at
    _goal = at
    _speed = Vector3.ZERO
    _turn = turn
    rotation.y = turn


# --- Un combattant tient dans SIZE octets ---

static func pack(f: Node3D, out: StreamPeerBuffer) -> void:
    out.put_u8(f.index)
    var pos: Vector3 = f.global_position
    var speed: Vector3 = f.velocity
    if not f.simulated:
        pos = f._goal
        speed = f._speed
    elif f.state == "baleine":
        speed += f.game.whale.direction() * f.game.whale.SPEED
    for k in 3:
        out.put_16(clampi(roundi(pos[k] * 64.0), -32767, 32767))
    for k in 3:
        out.put_8(clampi(roundi(speed[k] * 2.5), -127, 127))
    out.put_u8(roundi(wrapf(f.rotation.y if f.simulated else f._turn, 0.0, TAU) / TAU * 255.0) & 255)
    out.put_8(clampi(roundi(f.pitch * 80.0), -127, 127))
    out.put_u8(FLAGS.find(f.state) | (8 if f.grounded() else 0) | (16 if f.aiming else 0) | (32 if f.emote != "" else 0))
    var held: Dictionary = f.item()
    out.put_u8(Items.ORDER.find(held.get("id", "pistolet")) | (int(held.get("rarity", 0)) << 4))
    out.put_u8(clampi(ceili(f.health), 0, 255))
    out.put_u8(clampi(ceili(f.shield), 0, 255))
    var busy := 0
    if f.reload_time >= 0.0:
        busy = 1 + clampi(int(f.reload_time / float(Items.WEAPONS[held["id"]]["reload"]) * 100.0), 0, 100)
    elif f.use_time >= 0.0:
        busy = 128 + clampi(int(f.use_time / float(Items.HEALS[held["id"]]["time"]) * 100.0), 0, 100)
    out.put_u8(busy)
    for k in 3:
        out.put_16(clampi(roundi(f._hook_point[k] * 64.0), -32767, 32767) if f.state == "grappin" else 0)
    # Relique portée, pouvoir en cours, sprint
    out.put_u8((Reliques.ORDER.find(f.relic["id"]) + 1 if not f.relic.is_empty() else 0) | (16 if f.relic_time > 0.0 else 0) | (32 if f.sprinting else 0))


const SIZE := 24


func unpack(data: StreamPeerBuffer) -> void:
    var pos := Vector3(data.get_16(), data.get_16(), data.get_16()) / 64.0
    _speed = Vector3(data.get_8(), data.get_8(), data.get_8()) / 2.5
    _turn = data.get_u8() / 255.0 * TAU
    pitch = data.get_8() / 80.0
    var flags := data.get_u8()
    var held := data.get_u8()
    health = data.get_u8()
    shield = data.get_u8()
    var busy := data.get_u8()
    var point := Vector3(data.get_16(), data.get_16(), data.get_16()) / 64.0
    var extra := data.get_u8()
    var worn := extra & 15
    if worn == 0 or worn > Reliques.ORDER.size():
        relic = {}
    elif relic.get("id", "") != Reliques.ORDER[worn - 1]:
        relic = Reliques.item(Reliques.ORDER[worn - 1])
    relic_time = 1.0 if extra & 16 else 0.0
    sprinting = extra & 32 != 0
    _goal = pos
    _age = 0.0
    if not _fresh:
        _fresh = true
        global_position = pos
        rotation.y = _turn
    var next: String = FLAGS[mini(flags & 7, FLAGS.size() - 1)]
    if next != state:
        if next == "plane":
            model.glider.deploy()
            play("planeur")
        elif state == "plane":
            model.glider.fold()
        if next == "grappin":
            _hook_time = 0.0
            play("grappin")
        state = next
    _hook_point = point
    _floor = flags & 8 != 0
    aiming = flags & 16 != 0
    emote = "groove" if flags & 32 else ""
    var id: String = Items.ORDER[mini(held & 15, Items.ORDER.size() - 1)]
    var rarity := (held >> 4) & 3
    if item().get("id", "") != id or item().get("rarity", 0) != rarity:
        slot = 0
        slots[0] = Items.weapon(id, rarity) if Items.WEAPONS.has(id) else Items.heal(id)
        model.hold(item())
    reload_time = -1.0
    use_time = -1.0
    if busy >= 128 and Items.HEALS.has(id):
        use_time = (busy - 128) / 100.0 * float(Items.HEALS[id]["time"])
    elif busy > 0 and busy < 128 and Items.WEAPONS.has(id):
        reload_time = (busy - 1) / 100.0 * float(Items.WEAPONS[id]["reload"])


# Les dégâts sont appliqués par l'appareil qui commande la victime.
func take_damage(amount: float, from: Node3D) -> float:
    if not alive or from == null or game.finished or game.pause > 0.0:
        return 0.0
    game.tell({"t": "touche", "v": index, "d": from.index, "n": amount})
    return amount


func push(force: Vector3) -> void:
    game.tell({"t": "pousse", "v": index, "f": force})
