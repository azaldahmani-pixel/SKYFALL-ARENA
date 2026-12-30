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
var _leap := 0.0


var _edge := 0.0
var _jump_over := false
var _period := 0.0
var _wait := 0.0


func _ready() -> void:
    power = 0.55
    sprint_wish = true


# Choisit où atterrir et quand quitter la baleine.
func land_at(point: Vector3) -> void:
    goal = point
    var dir: Vector3 = game.whale.direction()
    var along: float = point.dot(dir) + game.whale.HALF
    _leap = clampf(along - randf_range(5.0, 45.0), 80.0, game.whale.LAST_CALL - 5.0)


func _physics_process(step: float) -> void:
    # Loin des joueurs, on réfléchit et on avance moins souvent
    _wait += step
    if _wait < _period - 0.004:
        return
    var delta := minf(_wait, 0.07)
    _wait = 0.0
    _mark_step()
    if game.finished:
        emote = "groove"
        move(delta, Vector3.ZERO, false)
        return
    _think -= delta
    if _think <= 0.0:
        _period = game.period(global_position)
        # Loin de tout joueur, on se décide un peu moins souvent
        _think = randf_range(0.25, 0.45) * (1.6 if _period > 0.05 else 1.0)
        _decide()

    var to_goal := goal - global_position
    to_goal.y = 0.0
    var direction := to_goal.normalized() if to_goal.length() > 1.2 else Vector3.ZERO
    var jump := false
    if state == "baleine":
        jump = game.whale.travelled > _leap
        direction = Vector3.ZERO
        if jump:
            _seat.x = signf((game.whale.global_basis.inverse() * to_goal).x + 0.01) * 4.0
    elif state == "chute" and to_goal.length() > altitude * 0.32 + 8.0 and altitude < 230.0:
        # Trop loin pour un piqué : on plane jusqu'au point choisi
        jump = velocity.y < -12.0
    elif state == "plane" and altitude > OPENING + 14.0 and to_goal.length() < altitude * 0.16:
        jump = true
    var outside: bool = game.is_outside(global_position)
    aiming = false
    if target and is_instance_valid(target) and target.alive and state in ["sol", "grappin", "ailes", "comete"]:
        direction = _fight(delta, direction, outside)
    else:
        target = null
        pitch = lerpf(pitch, 0.0, delta * 5.0)
        if direction.length() > 0.1:
            rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), delta * 8.0)

    if state == "comete" and target:
        direction = (target.global_position - global_position).normalized()
    elif state == "ailes":
        jump = altitude_above() < 9.0
    if state == "sol":
        direction = direction.rotated(Vector3.UP, _steer)
        # Bloqué : sauter, contourner, sinon grappin
        if direction.length() > 0.3 and real_speed() < 1.2 and not frozen:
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
        if flat.length() > game.island.edge(atan2(flat.z, flat.x)) - 9.0:
            direction = -flat.normalized()
        elif is_on_floor() and direction.length() > 0.1:
            # Lave ou eau gelée devant : contourner, ou sauter si c'est étroit
            _edge -= delta
            if _edge <= 0.0:
                _edge = 0.12
                _jump_over = false
                var way := direction.normalized()
                if _deadly(way * 2.6) and danger == "":
                    if not _deadly(way * 6.5):
                        _jump_over = true
                    else:
                        _steer = 1.5 if not _deadly(way.rotated(Vector3.UP, 1.5) * 3.0) else -1.5
                        _think = maxf(_think, 0.7)
            jump = jump or _jump_over
    move(delta, direction, jump)


func _deadly(offset: Vector3) -> bool:
    var p := global_position + offset
    var below := raycast(p + Vector3(0, 1.5, 0), p + Vector3.DOWN * 4.0, 1)
    return not below.is_empty() and game.island.hazard(below["position"] - Vector3(0, 0.05, 0)) != ""


func altitude_above() -> float:
    var below := raycast(global_position, global_position + Vector3.DOWN * 30.0, 1)
    return global_position.y - below["position"].y if not below.is_empty() else 0.0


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
        if gap < WAVE_RADIUS * 0.7 and randf() < 1.2 * delta:
            shock_wave()
    return direction


func _decide() -> void:
    if state in ["chute", "plane", "baleine"] or frozen:
        return
    if randf() < 0.3:
        _strafe = -_strafe
    # Juste après l'atterrissage, on cherche d'abord une arme
    var best: float = 14.0 if game.royale and game.elapsed < 80.0 else VIEW
    var found: Node3D = null
    for other in game.fighters:
        if not hostile(other) or not other.alive or other.state in ["chute", "plane", "baleine"]:
            continue
        var gap := global_position.distance_to(other.global_position)
        # Le Voile du Néant trompe les adversaires, sauf de tout près
        if other.veiled() and gap > 6.0:
            continue
        if gap < best and can_see(other):
            best = gap
            found = other
    if found != target:
        target = found
        _reaction = randf_range(0.45, 0.95) * _skill
    _look_around()
    _use_power(best)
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


# Se sert de sa relique au bon moment.
func _use_power(gap: float) -> void:
    if relic.is_empty() or relic_wait > 0.0 or state != "sol" or not is_on_floor():
        return
    var far := global_position.distance_to(goal)
    var use := false
    match relic["id"]:
        "ailes": use = target == null and far > 45.0 and randf() < 0.2
        "egide": use = target != null and gap < 32.0 and health < 85.0 and randf() < 0.3
        "comete": use = target != null and gap > 5.0 and gap < 15.0 and randf() < 0.3
        "voile": use = target != null and health < 45.0 and randf() < 0.4
        "sablier": use = health < 40.0 and not _past.is_empty() and _past[0][0] > health + 30.0
        "etoile": use = target != null and gap > 6.0 and gap < 26.0 and randf() < 0.25
    if use:
        use_relic(target.chest() if target else goal)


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
    # Parfois, un rempart ou un pilier pour se protéger
    if from and hostile(from) and is_on_floor() and randf() < 0.07 * (2.0 - _skill):
        var away := from.global_position - global_position
        if away.length() > 5.0:
            rotation.y = atan2(-away.x, -away.z)
            build("rempart" if randf() < 0.8 else "pilier")
    if from and target == null and hostile(from):
        use_time = -1.0
        target = from
        _reaction = randf_range(0.35, 0.7) * _skill
