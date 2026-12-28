extends CharacterBody3D
# Base commune au joueur et aux bots : déplacements, grappin, inventaire, combat.

signal died(fighter: Node3D, killer: Node3D)

const Character := preload("res://scripts/character.gd")
const Items := preload("res://scripts/items.gd")
const Sounds := preload("res://scripts/sounds.gd")

const SPEED := 6.8
const JUMP := 9.0
const GRAVITY := 22.0
const DASH_COOLDOWN := 5.0
const WAVE_COOLDOWN := 14.0
const WAVE_RADIUS := 8.0
const HOOK_RANGE := 48.0
const HOOK_SPEED := 27.0
const HOOK_CHARGES := 2
const HOOK_COOLDOWN := 7.0
const SLOTS := 5
const HEAD := 1.52

var game: Node3D
var model := Character.new()
var display_name := ""
var team := 0
var health := 100.0
var shield := 0.0
var slots: Array[Dictionary] = []
var slot := 0
var kills := 0
var alive := true
var state := "sol"
var frozen := false
var aiming := false
var pitch := 0.0
var power := 1.0
var emote := ""
var fire_wait := 0.0
var dash_wait := 0.0
var wave_wait := 0.0
var hooks := HOOK_CHARGES
var hook_wait := 0.0
var reload_time := -1.0
var use_time := -1.0

var _dash_time := 0.0
var _dash_dir := Vector3.ZERO
var _push := Vector3.ZERO
var _hook_point := Vector3.ZERO
var _hook_time := 0.0
var _alert := 0.0
var _rope := MeshInstance3D.new()
var _audio := AudioStreamPlayer3D.new()
var _skip := 0
var _skipped := 0.0


func setup(owner_game: Node3D, fighter_name: String, skin: String, glider: String, side: int) -> void:
    game = owner_game
    display_name = fighter_name
    team = side
    collision_layer = 2
    collision_mask = 1
    floor_snap_length = 0.45
    floor_max_angle = deg_to_rad(52.0)
    var shape := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.36
    capsule.height = 1.86
    shape.shape = capsule
    shape.position.y = 0.93
    add_child(shape)
    add_child(model)
    model.set_skin(skin)
    model.glider.build(glider)
    _audio.max_distance = 90.0
    _audio.unit_size = 9.0
    _audio.max_polyphony = 3
    add_child(_audio)
    var rope := BoxMesh.new()
    rope.size = Vector3(0.045, 0.045, 1.0)
    rope.material = game.glass(Color(0.35, 0.95, 1.0), 0.95)
    _rope.mesh = rope
    _rope.top_level = true
    _rope.visible = false
    add_child(_rope)
    reset()


func reset() -> void:
    health = 100.0
    shield = 0.0
    alive = true
    visible = true
    collision_layer = 2
    velocity = Vector3.ZERO
    state = "sol"
    emote = ""
    aiming = false
    dash_wait = 0.0
    wave_wait = 0.0
    fire_wait = 0.0
    hooks = HOOK_CHARGES
    hook_wait = 0.0
    slots.clear()
    for i in SLOTS:
        slots.append({})
    slots[0] = Items.weapon("pistolet")
    slot = -1
    select(0)
    model.glider.open = 0.0
    model.glider.fold()
    set_physics_process(true)


func hostile(other: Node3D) -> bool:
    return other != self and other.team != team


func chest() -> Vector3:
    return global_position + Vector3(0, 1.3, 0)


func item() -> Dictionary:
    return slots[slot]


func play(id: String) -> void:
    _audio.stream = Sounds.stream(id)
    _audio.play()


# ---------- Déplacements ----------

func move(delta: float, direction: Vector3, jump: bool) -> void:
    _timers(delta)
    if frozen:
        direction = Vector3.ZERO
        jump = false
    match state:
        "chute", "plane": _fly(delta, direction, jump)
        "grappin": _pull(delta, jump)
        _: _walk(delta, direction, jump)
    move_and_slide()
    _animate(delta)
    if global_position.y < -45.0:
        take_damage(9999.0, null)


func _timers(delta: float) -> void:
    fire_wait = maxf(0.0, fire_wait - delta)
    dash_wait = maxf(0.0, dash_wait - delta)
    wave_wait = maxf(0.0, wave_wait - delta)
    _alert = maxf(0.0, _alert - delta)
    if hooks < HOOK_CHARGES:
        hook_wait -= delta
        if hook_wait <= 0.0:
            hooks += 1
            hook_wait = HOOK_COOLDOWN
    if reload_time >= 0.0:
        var stats: Dictionary = Items.WEAPONS[item()["id"]]
        reload_time += delta
        if reload_time >= stats["reload"]:
            item()["ammo"] = stats["mag"]
            reload_time = -1.0
    if use_time >= 0.0:
        var stats: Dictionary = Items.HEALS[item()["id"]]
        use_time += delta
        if use_time >= stats["time"]:
            use_time = -1.0
            _consume(stats)


func _fly(delta: float, direction: Vector3, jump: bool) -> void:
    var gliding := state == "plane"
    var flat := Vector3(velocity.x, 0, velocity.z).move_toward(direction.limit_length(1.0) * (15.0 if gliding else 20.0), delta * 26.0)
    var fall := -7.0 if gliding else -30.0
    velocity = Vector3(flat.x, move_toward(velocity.y, fall, delta * (55.0 if gliding else 18.0)), flat.z)
    if not gliding:
        # Ouverture automatique à l'approche du sol
        var floor_hit := raycast(global_position, global_position + Vector3.DOWN * 30.0, 1)
        if jump or not floor_hit.is_empty() or global_position.y < 26.0:
            state = "plane"
            model.glider.deploy()
            play("planeur")
    if is_on_floor():
        state = "sol"
        model.glider.fold()


func _walk(delta: float, direction: Vector3, jump: bool) -> void:
    _dash_time = maxf(0.0, _dash_time - delta)
    _push = _push.move_toward(Vector3.ZERO, delta * 30.0)
    var speed := SPEED
    if use_time >= 0.0:
        speed = 3.6
    elif aiming:
        speed = 4.2
    var target := direction.limit_length(1.0) * speed
    var flat := Vector3(velocity.x, 0, velocity.z)
    var control := 65.0
    if not is_on_floor():
        # L'élan du grappin et des tremplins est conservé en l'air
        control = 9.0 if flat.length() > speed * 1.1 else 28.0
    flat = flat.move_toward(target, control * delta)
    if _dash_time > 0.0:
        flat = _dash_dir * 21.0
    velocity = Vector3(flat.x, velocity.y - GRAVITY * delta, flat.z)
    if is_on_floor():
        if jump:
            velocity.y = JUMP
            play("saut")
        for pad: Vector3 in game.island.jump_pads:
            if pad.distance_squared_to(global_position) < 2.6:
                velocity.y = 23.0
                play("tremplin")
    velocity += _push * delta * 10.0


func dash(direction: Vector3) -> void:
    if dash_wait > 0.0 or state != "sol" or not alive or frozen:
        return
    dash_wait = DASH_COOLDOWN
    _dash_time = 0.2
    direction.y = 0.0
    _dash_dir = direction.normalized() if direction.length() > 0.1 else -global_basis.z
    play("dash")


func hook(target: Vector3) -> bool:
    if hooks <= 0 or state in ["chute", "plane", "grappin"] or not alive or frozen:
        return false
    var from := chest()
    var hit := raycast(from, from + (target - from).normalized() * HOOK_RANGE, 1)
    if hit.is_empty() or from.distance_to(hit["position"]) < 3.0:
        return false
    if hooks == HOOK_CHARGES:
        hook_wait = HOOK_COOLDOWN
    hooks -= 1
    _hook_point = hit["position"] + hit["normal"] * 0.3
    _hook_time = 0.0
    state = "grappin"
    cancel()
    play("grappin")
    return true


func _pull(delta: float, jump: bool) -> void:
    _hook_time += delta
    var offset := _hook_point - chest()
    var dir := offset.normalized()
    # Petit temps de vol du crochet, puis traction
    if _hook_time < 0.12:
        velocity = velocity.move_toward(Vector3.ZERO, delta * 30.0)
        return
    velocity = velocity.move_toward(dir * HOOK_SPEED, delta * 110.0)
    var stuck := _hook_time > 0.4 and get_real_velocity().length() < 4.0
    if offset.length() < 1.7 or _hook_time > 2.6 or jump or stuck:
        state = "sol"
        # Élan de sortie : assez haut pour passer par-dessus un rebord
        velocity = Vector3(dir.x * 11.0, maxf(9.5, velocity.y * 0.5), dir.z * 11.0)
        if stuck or offset.length() < 1.7:
            velocity.x *= 0.45
            velocity.z *= 0.45


func shock_wave() -> void:
    if wave_wait > 0.0 or state != "sol" or not alive or frozen:
        return
    wave_wait = WAVE_COOLDOWN
    play("onde")
    game.show_wave(global_position, WAVE_RADIUS)
    for other in game.fighters.duplicate():
        if not hostile(other) or not other.alive:
            continue
        var offset: Vector3 = other.global_position - global_position
        if offset.length() < WAVE_RADIUS:
            offset.y = 0.0
            other.push(offset.normalized() * 15.0)
            var dealt: float = other.take_damage(25.0 * power, self)
            landed_hit(other, dealt, false, other.chest())


func push(force: Vector3) -> void:
    _push = force
    velocity.y = 6.5


func _animate(delta: float) -> void:
    _draw_rope()
    # Les personnages lointains sont animés moins souvent
    _skipped += delta
    _skip += 1
    var far: float = game.camera_position().distance_to(global_position)
    if far > 45.0 and _skip % (3 if far < 90.0 else 6) != 0:
        return
    model.move = global_basis.inverse() * velocity
    model.on_floor = is_on_floor()
    model.pose = state
    model.pitch = pitch
    model.emote = emote
    model.aiming = 1.0 if aiming or _alert > 0.0 else 0.0
    var held := item()
    model.reload = reload_time / float(Items.WEAPONS[held["id"]]["reload"]) if reload_time >= 0.0 else -1.0
    model.using = use_time / float(Items.HEALS[held["id"]]["time"]) if use_time >= 0.0 else -1.0
    model.update(_skipped)
    _skipped = 0.0


func _draw_rope() -> void:
    _rope.visible = state == "grappin"
    if not _rope.visible:
        return
    var from := model.left_hand()
    var to := from.lerp(_hook_point, clampf(_hook_time / 0.12, 0.05, 1.0))
    var length := from.distance_to(to)
    if length < 0.1:
        return
    var up := Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT
    _rope.look_at_from_position((from + to) / 2.0, to, up)
    _rope.scale = Vector3(1, 1, length)


# ---------- Inventaire ----------

func cancel() -> void:
    reload_time = -1.0
    use_time = -1.0


func select(index: int) -> void:
    if index == slot or index < 0 or index >= SLOTS or slots[index].is_empty():
        return
    slot = index
    cancel()
    aiming = false
    fire_wait = maxf(fire_wait, 0.25)
    model.hold(item())


func cycle(step: int) -> void:
    for k in range(1, SLOTS):
        var index := posmod(slot + step * k, SLOTS)
        if not slots[index].is_empty():
            select(index)
            return


func find(id: String) -> int:
    for i in SLOTS:
        if slots[i].get("id", "") == id:
            return i
    return -1


# Ramassage automatique ; faux si l'objet demande un échange.
func collect(loot: Dictionary) -> bool:
    var same := find(loot["id"])
    if loot["type"] == "soin":
        var stack: int = Items.HEALS[loot["id"]]["stack"]
        if same >= 0:
            if slots[same]["count"] >= stack:
                return false
            slots[same]["count"] = mini(stack, slots[same]["count"] + loot["count"])
            return true
    elif same >= 0:
        if slots[same]["rarity"] >= loot["rarity"]:
            return false
        slots[same] = loot
        if same == slot:
            cancel()
            model.hold(loot)
        return true
    for i in SLOTS:
        if slots[i].is_empty():
            slots[i] = loot
            if loot["type"] == "arme" and item()["id"] == "pistolet":
                select(i)
            return true
    return false


# Échange avec l'objet en main. Renvoie l'objet lâché.
func swap(loot: Dictionary) -> Dictionary:
    var old := item()
    slots[slot] = loot
    cancel()
    model.hold(loot)
    return old


func reload() -> void:
    var held := item()
    if held["type"] != "arme" or reload_time >= 0.0 or held["ammo"] >= Items.WEAPONS[held["id"]]["mag"]:
        return
    reload_time = 0.0
    play("recharge")


# Déclenche l'objet en main : tir ou soin.
func trigger(target: Vector3, extra_spread := 0.0) -> void:
    if not alive or frozen or state in ["chute", "plane"] or fire_wait > 0.0:
        return
    if item()["type"] == "arme":
        shoot(target, extra_spread)
    elif use_time < 0.0 and state == "sol" and can_use(item()["id"]):
        use_time = 0.0
        play("soin")


func can_use(id: String) -> bool:
    var stats: Dictionary = Items.HEALS[id]
    if stats["health"] > 0.0:
        return health < stats["limit"]
    return shield < stats["limit"]


func _consume(stats: Dictionary) -> void:
    if stats["health"] > 0.0:
        health = minf(stats["limit"], health + stats["health"])
    else:
        shield = maxf(shield, minf(stats["limit"], shield + stats["shield"]))
    play("bouclier")
    game.show_burst(chest(), stats["color"], 10, 2.5)
    item()["count"] -= 1
    if item()["count"] <= 0:
        slots[slot] = {}
        for i in SLOTS:
            if not slots[i].is_empty():
                select(i)
                return
        # Inventaire vide : on garde toujours un pistolet de secours
        slots[slot] = Items.weapon("pistolet")
        model.hold(item())


# ---------- Combat ----------

func shoot(target: Vector3, extra_spread: float) -> void:
    var held := item()
    var stats: Dictionary = Items.WEAPONS[held["id"]]
    if reload_time >= 0.0:
        # Le pompe peut interrompre sa recharge
        if held["id"] != "pompe" or held["ammo"] <= 0:
            return
        reload_time = -1.0
    if held["ammo"] <= 0:
        reload()
        return
    held["ammo"] -= 1
    fire_wait = stats["delay"]
    _alert = 1.6
    var from := chest() + Vector3(0, 0.15, 0)
    var forward := (target - from).normalized()
    var spread: float = stats["spread"]
    if held["id"] == "sniper" and aiming:
        spread = 0.0
    elif aiming:
        spread *= 0.45
    elif Vector2(velocity.x, velocity.z).length() > 4.5 or not is_on_floor():
        spread *= 1.35
    spread += extra_spread
    var reach: float = stats["range"]
    var hits := {}
    var muzzle := model.muzzle()
    for p in stats["pellets"]:
        var dir := (forward + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * spread).normalized()
        var hit := raycast(from, from + dir * reach, 3)
        var end: Vector3 = hit.get("position", from + dir * reach)
        if p % 2 == 0:
            game.show_tracer(muzzle, end, Items.RARITY[held["rarity"]]["color"])
        if hit.is_empty():
            continue
        var victim: Node3D = hit["collider"]
        if not victim.has_method("take_damage"):
            if p < 3:
                game.show_burst(end, Color(0.95, 0.9, 0.75), 4, 2.0)
            continue
        if not hostile(victim):
            continue
        var head: bool = end.y - victim.global_position.y > HEAD
        var amount: float = stats["damage"] * Items.RARITY[held["rarity"]]["power"] * power
        if held["id"] == "pompe":
            amount *= lerpf(1.0, 0.3, clampf(from.distance_to(end) / reach, 0.0, 1.0))
        if head:
            amount *= stats["head"]
        var total: Array = hits.get(victim, [0.0, false, end])
        hits[victim] = [total[0] + amount, total[1] or head, end]
    model.fire()
    play("tir_" + held["id"])
    game.show_flash(muzzle, 1.6 if held["id"] in ["pompe", "sniper"] else 1.0)
    for victim: Node3D in hits:
        var dealt: float = victim.take_damage(hits[victim][0], self)
        game.show_burst(hits[victim][2], Color(0.4, 0.8, 1.0) if victim.shield > 0.0 else Color(1.0, 0.85, 0.4), 6, 3.0)
        landed_hit(victim, dealt, hits[victim][1], hits[victim][2])
    if held["ammo"] <= 0:
        reload()


func landed_hit(_victim: Node3D, _amount: float, _head: bool, _at: Vector3) -> void:
    pass


func raycast(from: Vector3, to: Vector3, mask: int) -> Dictionary:
    var query := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()])
    return get_world_3d().direct_space_state.intersect_ray(query)


func can_see(other: Node3D) -> bool:
    return raycast(chest(), other.chest(), 1).is_empty()


func take_damage(amount: float, from: Node3D) -> float:
    if not alive or game.finished or game.pause > 0.0:
        return 0.0
    var absorbed := minf(shield, amount)
    # La zone et les chutes ignorent le bouclier
    if from == null:
        absorbed = 0.0
    shield -= absorbed
    health -= amount - absorbed
    was_hit(from)
    if health <= 0.0:
        health = 0.0
        alive = false
        collision_layer = 0
        visible = false
        _rope.visible = false
        cancel()
        set_physics_process(false)
        if from:
            from.kills += 1
        game.show_burst(chest(), Color(0.4, 0.95, 1.0), 22, 6.0)
        died.emit(self, from)
    return amount


func was_hit(_from: Node3D) -> void:
    pass
