extends CharacterBody3D
# Base commune au joueur et aux bots.

signal died(fighter: Node3D, killer: Node3D)

const Model := preload("res://scripts/model.gd")
const Sfx := preload("res://scripts/sfx.gd")

const SPEED := 6.5
const JUMP := 8.8
const GRAVITY := 22.0
const DASH_COOLDOWN := 5.0
const WAVE_COOLDOWN := 12.0
const WAVE_RADIUS := 9.0
const WEAPONS := [
    {"name": "Pistolet", "damage": 12.0, "delay": 0.32, "range": 60.0, "spread": 0.018, "color": Color(0.8, 0.85, 0.95), "length": 0.6},
    {"name": "Fusil à impulsion", "damage": 10.0, "delay": 0.13, "range": 75.0, "spread": 0.025, "color": Color(0.2, 0.75, 1.0), "length": 1.0},
    {"name": "Canon plasma", "damage": 30.0, "delay": 0.55, "range": 65.0, "spread": 0.012, "color": Color(0.65, 0.35, 1.0), "length": 1.2},
    {"name": "Rayon stellaire", "damage": 65.0, "delay": 1.15, "range": 130.0, "spread": 0.002, "color": Color(1.0, 0.75, 0.2), "length": 1.6},
]

var game: Node3D
var model: Model
var display_name := ""
var health := 100.0
var shield := 0.0
var weapon := 0
var kills := 0
var alive := true
var gliding := true
var dancing := false
var fire_wait := 0.0
var dash_wait := 0.0
var wave_wait := 0.0

var _dash_time := 0.0
var _dash_dir := Vector3.ZERO
var _push := Vector3.ZERO
var _audio := AudioStreamPlayer3D.new()


func setup(owner_game: Node3D, fighter_name: String, color: Color) -> void:
    game = owner_game
    display_name = fighter_name
    collision_layer = 2
    collision_mask = 1
    floor_snap_length = 0.4
    floor_max_angle = deg_to_rad(50.0)
    var shape := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.4
    capsule.height = 1.9
    shape.shape = capsule
    shape.position.y = 0.95
    add_child(shape)
    model = Model.new()
    add_child(model)
    model.build(color)
    _audio.max_distance = 60.0
    _audio.unit_size = 8.0
    add_child(_audio)
    set_weapon(0)


func chest() -> Vector3:
    return global_position + Vector3(0, 1.25, 0)


func set_weapon(index: int) -> void:
    weapon = index
    model.set_weapon(WEAPONS[index]["color"], WEAPONS[index]["length"])


func play(id: String) -> void:
    _audio.stream = Sfx.get_sound(id)
    _audio.play()


func move(delta: float, direction: Vector3, jump: bool) -> void:
    fire_wait = maxf(0.0, fire_wait - delta)
    dash_wait = maxf(0.0, dash_wait - delta)
    wave_wait = maxf(0.0, wave_wait - delta)
    _dash_time = maxf(0.0, _dash_time - delta)
    _push = _push.move_toward(Vector3.ZERO, delta * 28.0)

    var target := direction.limit_length(1.0) * (14.0 if gliding else SPEED)
    if _dash_time > 0.0:
        target = _dash_dir * 20.0
    var control := 60.0 if is_on_floor() else 26.0
    var flat := Vector3(velocity.x, 0, velocity.z).move_toward(target, control * delta)
    if _dash_time > 0.0:
        flat = target
    velocity.x = flat.x
    velocity.z = flat.z
    velocity.y -= GRAVITY * delta
    if gliding:
        velocity.y = maxf(velocity.y, -11.0)
    if is_on_floor():
        gliding = false
        if jump:
            velocity.y = JUMP
            play("saut")
        for pad: Vector3 in game.island.jump_pads:
            if pad.distance_squared_to(global_position) < 2.2:
                velocity.y = 19.0
                play("tremplin")
    velocity += _push * delta * 10.0
    move_and_slide()
    model.animate(delta, Vector2(velocity.x, velocity.z).length(), is_on_floor(), gliding, dancing)
    if global_position.y < -35.0:
        take_damage(9999.0, null)


func dash(direction: Vector3) -> void:
    if dash_wait > 0.0 or gliding or not alive:
        return
    dash_wait = DASH_COOLDOWN
    _dash_time = 0.2
    _dash_dir = direction.normalized() if direction.length() > 0.1 else -global_basis.z
    play("dash")


func shock_wave() -> void:
    if wave_wait > 0.0 or gliding or not alive:
        return
    wave_wait = WAVE_COOLDOWN
    play("onde")
    game.show_wave(global_position, WAVE_RADIUS)
    for other in game.fighters.duplicate():
        if other == self or not other.alive:
            continue
        var offset: Vector3 = other.global_position - global_position
        if offset.length() < WAVE_RADIUS:
            offset.y = 0.0
            other.push(offset.normalized() * 14.0)
            other.take_damage(30.0, self)


func push(force: Vector3) -> void:
    _push = force
    velocity.y = 6.0


func shoot(target: Vector3, extra_spread := 0.0) -> void:
    if fire_wait > 0.0 or gliding or not alive:
        return
    var stats: Dictionary = WEAPONS[weapon]
    fire_wait = stats["delay"]
    var from := chest()
    var spread: float = stats["spread"] + extra_spread
    var reach: float = stats["range"]
    var dir := (target - from).normalized()
    dir = (dir + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * spread).normalized()
    var hit := raycast(from, from + dir * reach, 3)
    var end: Vector3 = hit.get("position", from + dir * reach)
    game.show_tracer(model.muzzle.global_position, end, stats["color"])
    play("tir")
    if hit and hit["collider"].has_method("take_damage"):
        var victim: Node3D = hit["collider"]
        victim.take_damage(stats["damage"], self)
        landed_hit(victim)


func landed_hit(_victim: Node3D) -> void:
    pass


func raycast(from: Vector3, to: Vector3, mask: int) -> Dictionary:
    var query := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()])
    return get_world_3d().direct_space_state.intersect_ray(query)


func can_see(other: Node3D) -> bool:
    return raycast(chest(), other.chest(), 1).is_empty()


func take_damage(amount: float, from: Node3D) -> void:
    if not alive or game.finished:
        return
    var absorbed := minf(shield, amount)
    shield -= absorbed
    health -= amount - absorbed
    was_hit(from)
    if health <= 0.0:
        health = 0.0
        alive = false
        collision_layer = 0
        visible = false
        set_physics_process(false)
        if from:
            from.kills += 1
        died.emit(self, from)


func was_hit(_from: Node3D) -> void:
    pass


# Renvoie vrai si l'objet a servi à quelque chose.
func collect(kind: String, value: int) -> bool:
    match kind:
        "arme":
            if value <= weapon:
                return false
            set_weapon(value)
        "bouclier":
            if shield >= 100.0:
                return false
            shield = minf(100.0, shield + 50.0)
        "soin":
            if health >= 100.0:
                return false
            health = minf(100.0, health + 50.0)
    play("butin")
    return true
