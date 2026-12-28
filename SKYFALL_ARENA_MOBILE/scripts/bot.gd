extends "res://scripts/fighter.gd"
# Combattant contrôlé par l'ordinateur, allié ou adversaire.

const VIEW := 48.0

var target: Node3D
var goal := Vector3.ZERO
var _think := randf() * 0.4
var _reaction := 0.0
var _strafe := 1.0
var _steer := 0.0
var _stuck := 0.0
var _skill := randf_range(0.75, 1.3)
var _burst := 0.0


func _ready() -> void:
    power = 0.72


func land_at(point: Vector3) -> void:
    goal = point


func _physics_process(delta: float) -> void:
    if game.finished:
        emote = "groove"
        move(delta, Vector3.ZERO, false)
        return
    _think -= delta
    if _think <= 0.0:
        _think = randf_range(0.25, 0.45)
        _decide()

    var to_goal := goal - global_position
    to_goal.y = 0.0
    var direction := to_goal.normalized() if to_goal.length() > 1.2 else Vector3.ZERO
    var jump := false
    var outside: bool = game.is_outside(global_position)
    aiming = false
    if target and is_instance_valid(target) and target.alive and state in ["sol", "grappin"]:
        direction = _fight(delta, direction, outside)
    else:
        target = null
        pitch = lerpf(pitch, 0.0, delta * 5.0)
        if direction.length() > 0.1:
            rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), delta * 8.0)

    if state == "sol":
        direction = direction.rotated(Vector3.UP, _steer)
        # Bloqué : sauter, contourner, sinon grappin
        if direction.length() > 0.3 and get_real_velocity().length() < 1.2 and not frozen:
            _stuck += delta
            jump = _stuck > 0.15 and is_on_floor()
            if _stuck > 1.1:
                _stuck = 0.0
                _steer = [-1.7, 1.7, 2.6].pick_random()
                _think = 0.7
                if randf() < 0.4:
                    hook(global_position + Vector3(direction.x * 6.0, 9.0, direction.z * 6.0))
        else:
            _stuck = maxf(0.0, _stuck - delta)
        # Ne jamais tomber de l'île
        var flat := Vector3(global_position.x, 0, global_position.z)
        if flat.length() > 122.0:
            direction = -flat.normalized()
    move(delta, direction, jump)


func _fight(delta: float, direction: Vector3, outside: bool) -> Vector3:
    var offset := target.global_position - global_position
    var gap := offset.length()
    var forward := Vector3(offset.x, 0, offset.z).normalized()
    if forward.length() < 0.5:
        return direction
    rotation.y = lerp_angle(rotation.y, atan2(-forward.x, -forward.z), delta * 14.0)
    pitch = lerpf(pitch, atan2(target.chest().y - chest().y, maxf(0.5, Vector2(offset.x, offset.z).length())), delta * 12.0)
    aiming = gap > 14.0 and item()["type"] == "arme"
    if not outside:
        var ideal := 17.0
        match item().get("id", ""):
            "pompe": ideal = 6.0
            "sniper": ideal = 34.0
        direction = forward.cross(Vector3.UP) * _strafe
        if gap > ideal + 5.0:
            direction += forward * 1.4
        elif gap < ideal - 5.0:
            direction -= forward
    _reaction -= delta
    if _reaction <= 0.0 and item()["type"] == "arme":
        # Rafales courtes, moins précises de loin
        _burst -= delta
        if _burst < -0.5:
            _burst = randf_range(0.5, 1.1)
        if _burst > 0.0 or item()["id"] in ["pompe", "sniper"]:
            var before := fire_wait
            trigger(target.chest() + Vector3(0, randf_range(-0.2, 0.25), 0), 0.03 * _skill + 0.0006 * gap)
            if before <= 0.0 and fire_wait > 0.0:
                fire_wait = maxf(fire_wait * 1.2, 0.17)
        if gap < WAVE_RADIUS * 0.7 and randf() < 0.02:
            shock_wave()
    return direction


func _decide() -> void:
    if state in ["chute", "plane"] or frozen:
        return
    if randf() < 0.3:
        _strafe = -_strafe
    # Juste après l'atterrissage, on cherche d'abord une arme
    var best: float = 14.0 if game.royale and game.elapsed < 55.0 else VIEW
    var found: Node3D = null
    for other in game.fighters:
        if not hostile(other) or not other.alive or other.state in ["chute", "plane"]:
            continue
        var gap := global_position.distance_to(other.global_position)
        if gap < best and can_see(other):
            best = gap
            found = other
    if found != target:
        target = found
        _reaction = randf_range(0.45, 0.95) * _skill
    _look_around()
    if target:
        _choose_weapon(best)
        if randf() < 0.05:
            dash(global_basis.x * _strafe)
        return
    _heal()
    game.pick_up(self)
    if game.is_outside(global_position):
        goal = game.random_point(game.next_radius * 0.6)
        if randf() < 0.3:
            dash(goal - global_position)
        elif randf() < 0.12:
            hook(global_position + (goal - global_position).normalized() * 25.0 + Vector3(0, 10.0, 0))
        return
    if global_position.distance_to(goal) > 22.0 and randf() < 0.08:
        hook(global_position + (goal - global_position).normalized() * 24.0 + Vector3(0, randf_range(6.0, 16.0), 0))
    var loot: Vector3 = game.nearest_loot(self, 30.0)
    if loot != Vector3.INF:
        goal = loot
    elif Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 3.0 or randf() < 0.02 or game.is_outside(goal):
        goal = game.team_goal(self)


# Trois rayons devant soi : choisit le côté libre.
func _look_around() -> void:
    _steer = 0.0
    var direction := goal - global_position
    direction.y = 0.0
    if direction.length() < 2.5 or target:
        return
    direction = direction.normalized()
    var from := global_position + Vector3(0, 0.7, 0)
    for angle: float in [0.0, 0.6, -0.6, 1.1, -1.1, 1.7, -1.7]:
        if raycast(from, from + direction.rotated(Vector3.UP, angle) * 3.0, 1).is_empty():
            _steer = angle
            return


func _choose_weapon(gap: float) -> void:
    if reload_time >= 0.0:
        return
    var order := ["assaut", "pistolet", "pompe", "sniper"]
    if gap < 11.0:
        order = ["pompe", "assaut", "pistolet", "sniper"]
    elif gap > 32.0:
        order = ["sniper", "assaut", "pistolet", "pompe"]
    for id: String in order:
        var index := find(id)
        if index >= 0:
            select(index)
            return


func _heal() -> void:
    if use_time >= 0.0:
        return
    for id: String in ["kit", "mini", "gros"]:
        var index := find(id)
        if index < 0 or not can_use(id) or id == "kit" and health > 60.0:
            continue
        select(index)
        trigger(chest())
        return
    _choose_weapon(20.0)
    if item()["type"] == "arme" and item()["ammo"] < Items.WEAPONS[item()["id"]]["mag"] * 0.6:
        reload()


func was_hit(from: Node3D) -> void:
    if from and target == null and hostile(from):
        use_time = -1.0
        target = from
        _reaction = randf_range(0.35, 0.7) * _skill
