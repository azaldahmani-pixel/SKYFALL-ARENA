extends "res://scripts/fighter.gd"
# Adversaire contrôlé par l'ordinateur.

const VIEW := 34.0

var target: Node3D
var _goal := Vector3.ZERO
var _think := randf() * 0.4
var _reaction := 0.0
var _strafe := 1.0
var _avoid := 0.0
var _avoid_side := 1.0


func _ready() -> void:
    _goal = game.random_point(70.0)


func _physics_process(delta: float) -> void:
    if game.finished:
        dancing = true
        move(delta, Vector3.ZERO, false)
        return
    _think -= delta
    if _think <= 0.0:
        _think = randf_range(0.3, 0.5)
        _decide()

    var direction := _goal - global_position
    direction.y = 0.0
    var jump := false
    var outside: bool = game.is_outside(global_position)
    if target and target.alive and not gliding:
        var to_target := target.global_position - global_position
        look_at(global_position + Vector3(to_target.x, 0, to_target.z).normalized() + Vector3(0.0001, 0, 0))
        if not outside:
            var forward := Vector3(to_target.x, 0, to_target.z).normalized()
            var gap := to_target.length()
            direction = forward.cross(Vector3.UP) * _strafe
            if gap > 16.0:
                direction += forward
            elif gap < 7.0:
                direction -= forward
        _reaction -= delta
        if _reaction <= 0.0:
            shoot(target.chest(), 0.055)
            if fire_wait > 0.0:
                fire_wait = maxf(fire_wait, 0.24)
            if to_target.length() < WAVE_RADIUS * 0.7:
                shock_wave()
    elif direction.length() > 0.5:
        rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), delta * 8.0)

    # Contourner les murs
    if is_on_wall() and is_on_floor() and _avoid <= 0.0:
        _avoid = randf_range(0.5, 1.0)
        _avoid_side = [-1.0, 1.0].pick_random()
        jump = true
    if _avoid > 0.0:
        _avoid -= delta
        direction = direction.rotated(Vector3.UP, _avoid_side * 1.4)
    # Ne jamais tomber de l'île
    var flat := Vector3(global_position.x, 0, global_position.z)
    if flat.length() > 79.0:
        direction = -flat
    if direction.length() > 1.0:
        direction = direction.normalized()
    move(delta, direction, jump)


func _decide() -> void:
    if randf() < 0.3:
        _strafe = -_strafe
    if gliding:
        return
    var best := VIEW
    var found: Node3D = null
    for other in game.fighters:
        if other == self or not other.alive or other.gliding:
            continue
        var gap := global_position.distance_to(other.global_position)
        if gap < best and can_see(other):
            best = gap
            found = other
    if found != target:
        target = found
        _reaction = randf_range(0.4, 0.9)
    if game.is_outside(global_position):
        _goal = game.random_point(game.next_radius * 0.6)
        dash(_goal - global_position)
        return
    var loot: Vector3 = game.nearest_loot(self, 26.0)
    if loot != Vector3.INF:
        _goal = loot
    elif Vector2(_goal.x - global_position.x, _goal.z - global_position.z).length() < 3.0 or randf() < 0.04 or game.is_outside(_goal):
        _goal = game.random_point(game.next_radius * 0.8)


func was_hit(from: Node3D) -> void:
    if from and target == null:
        target = from
        _reaction = randf_range(0.3, 0.6)
