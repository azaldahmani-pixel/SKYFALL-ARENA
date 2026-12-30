extends CharacterBody3D
# Base commune au joueur et aux bots : déplacements, grappin, inventaire, combat.

signal died(fighter: Node3D, killer: Node3D)

const Character := preload("res://scripts/character.gd")
const Items := preload("res://scripts/items.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Piece := preload("res://scripts/piece.gd")
const Reliques := preload("res://scripts/reliques.gd")
const Worn := preload("res://scripts/relique_portee.gd")

const SPEED := 5.5
const SPRINT := 8.4
const STAMINA := 10.0         # secondes de sprint, et autant pour tout récupérer
const JUMP := 8.8
const GRAVITY := 22.0
const DASH_COOLDOWN := 6.0
const WAVE_COOLDOWN := 14.0
const WAVE_RADIUS := 7.0
const HOOK_RANGE := 48.0
const HOOK_SPEED := 20.0
const HOOK_CHARGES := 2
const HOOK_COOLDOWN := 7.0
const SLOTS := 5
const HEAD := 1.52
const GLIDE_FALL := -6.5
const GLIDE_SPEED := 14.0
const DIVE_FALL := -44.0
const DIVE_SPEED := 12.0
const OPENING := 28.0        # hauteur où le planeur s'ouvre tout seul
const SLAM_RADIUS := 7.5
const SLAM_DAMAGE := 40.0

var game: Node3D
var index := 0                # rang dans la partie, identique sur tous les appareils
var owner_id := 1             # appareil qui commande ce combattant
var simulated := true         # commandé ici, ou simple reflet d'un autre appareil
var model := Character.new()
var display_name := ""
var team := 0
var health := 100.0
var shield := 0.0
var slots: Array[Dictionary] = []
var slot := 0
var kills := 0
var alive := true
var state := "sol"             # sol, chute (piqué), plane, grappin, baleine, ailes, comete
var frozen := false
var aiming := false
var pitch := 0.0
var power := 1.0
var emote := ""
var fire_wait := 0.0
# Qualité fluide : le calcul avance trente fois par seconde, l'image glisse entre deux positions
var _was := Vector3.ZERO
var _was_turn := 0.0
var _mark := 0
var _span := 1
# Tremplins et colonnes de vent à moins de 14 m
var _pads: Array[Vector3] = []
var _lifts: Array[Dictionary] = []
var dash_wait := 0.0
var wave_wait := 0.0
var hooks := HOOK_CHARGES
var hook_wait := 0.0
var reload_time := -1.0
var use_time := -1.0
var energy := 100.0           # pour les constructions de lumière
var altitude := 0.0
var _rescue := false          # une bourrasque ramène vers l'île, une fois par saut
var _gust := 0.0
var lifted := false
var stamina := STAMINA
var spent := false            # à bout de souffle : il faut tout récupérer
var sprint_wish := false
var sprinting := false
var relic := {}
var relic_wait := 0.0
var relic_time := 0.0         # durée restante du pouvoir
var soil := {"id": "prairie", "speed": 1.0, "grip": 1.0, "gravity": 1.0, "jump": 1.0, "heal": 0.0, "energy": 1.0, "dust": Color(0.5, 0.5, 0.4)}
var wind := Vector3.ZERO      # poussée venue du décor, remise à zéro à chaque image

var _seat := Vector2.ZERO     # place sur le dos de la baleine
var _build_wait := 0.0
var _lift_sound := 0.0
var _dash_time := 0.0
var _dash_dir := Vector3.ZERO
var _push := Vector3.ZERO
var _hook_point := Vector3.ZERO
var _hook_time := 0.0
var _alert := 0.0
var _rope := MeshInstance3D.new()
var _audio := AudioStreamPlayer3D.new()
var _calm := 0.0              # après un tir, le sprint attend un instant
var _flap := 0.0
var _airtime := 0.0
var _past: Array = []         # [vie, bouclier, position] des 4 dernières secondes
var _past_wait := 0.0
var _worn: Worn
var _worn_id := ""
var _veiled := false
var _steps := 0
var _soil_wait := 0.0
var _chill := 0
var _peace := 0.0             # secondes écoulées depuis la dernière blessure
var danger := ""              # "lave", "gel" ou rien
var _skipped := 0.0
var _pace := 1.0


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
    energy = 100.0
    stamina = STAMINA
    spent = false
    sprinting = false
    relic = {}
    relic_wait = 0.0
    relic_time = 0.0
    wind = Vector3.ZERO
    _past.clear()
    slots.clear()
    for i in SLOTS:
        slots.append({})
    slots[0] = Items.weapon("pistolet")
    slot = -1
    select(0)
    model.position = Vector3.ZERO
    model.rotation.y = 0.0
    model.glider.open = 0.0
    model.glider.fold()
    set_physics_process(true)


# Reflet du tir d'un combattant commandé par un autre appareil.
func echo_shot(id: String, rarity: int, ends: PackedVector3Array) -> void:
    _alert = 1.6
    var muzzle := model.muzzle()
    for end in ends:
        game.show_tracer(muzzle, end, Items.RARITY[rarity]["color"])
    model.fire()
    play("tir_" + id)
    game.show_flash(muzzle, 1.6 if id in ["pompe", "sniper"] else 1.0)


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
        "baleine":
            _ride(delta, direction, jump)
            _animate(delta)
            return
        "chute", "plane": _fly(delta, direction, jump)
        "grappin": _pull(delta, jump)
        "ailes": _soar(delta, direction, jump)
        "comete": _comet(delta, direction)
        _: _walk(delta, direction, jump)
    _slide(delta)
    if state == "sol" and is_on_wall() and is_on_floor() and direction.length() > 0.2:
        _step_up(direction)
    wind = Vector3.ZERO
    _animate(delta)
    if global_position.y < -45.0:
        take_damage(9999.0, null)


# Un combattant lointain avance moins souvent, mais d'un pas plus long.
func _slide(delta: float) -> void:
    _pace = maxf(1.0, delta / get_physics_process_delta_time())
    if _pace < 1.01:
        _pace = 1.0
        move_and_slide()
    else:
        velocity *= _pace
        move_and_slide()
        velocity /= _pace
    # Coincé entre deux pentes : la vitesse de chute ne s'accumule pas, sinon on finirait par traverser le sol
    if velocity.y < -12.0 and get_real_velocity().y / _pace > velocity.y * 0.3:
        velocity.y = -4.0


func real_speed() -> float:
    return get_real_velocity().length() / _pace


# Seuils, marches et rebords bas : on les franchit en marchant.
func _step_up(direction: Vector3) -> void:
    var ahead := Vector3(direction.x, 0, direction.z).normalized() * 0.4
    var up := Vector3.UP * 0.5
    if test_move(global_transform, up) or test_move(global_transform.translated(up), ahead):
        return
    var hit: Dictionary = raycast(global_position + ahead + up, global_position + ahead, 1)
    if hit.is_empty() or hit["normal"].y < 0.7:
        return
    var rise: float = hit["position"].y - global_position.y
    if rise > 0.03:
        global_position += Vector3(0, rise + 0.02, 0) + ahead * 0.35


func _timers(delta: float) -> void:
    # Le petit reste compte pour le tir suivant : même cadence à 30 ou 60 calculs par seconde
    fire_wait = maxf(-minf(delta, 0.034), fire_wait - delta)
    dash_wait = maxf(0.0, dash_wait - delta)
    wave_wait = maxf(0.0, wave_wait - delta)
    _alert = maxf(0.0, _alert - delta)
    _build_wait = maxf(0.0, _build_wait - delta)
    _lift_sound = maxf(0.0, _lift_sound - delta)
    energy = minf(100.0, energy + delta * game.energy_flow(self))
    _calm = maxf(0.0, _calm - delta)
    _peace += delta
    _soil_wait -= delta
    if _soil_wait <= 0.0:
        _soil_wait = randf_range(0.07, 0.1)
        soil = game.island.soil(global_position)
        danger = game.island.hazard(global_position)
        _pads.clear()
        for pad: Vector3 in game.island.jump_pads:
            if absf(pad.x - global_position.x) < 14.0 and absf(pad.z - global_position.z) < 14.0:
                _pads.append(pad)
        _lifts.clear()
        for lift: Dictionary in game.island.lifts:
            var foot: Vector3 = lift["pos"]
            if absf(foot.x - global_position.x) < 14.0 and absf(foot.z - global_position.z) < 14.0:
                _lifts.append(lift)
        if danger == "gel":
            _chill += 1
            if _chill % 6 == 0:
                take_damage(2.5, null)
        else:
            _chill = 0
    if soil["heal"] > 0.0 and _peace > 6.0 and health < 100.0 and state == "sol":
        health = minf(100.0, health + float(soil["heal"]) * delta)
    if soil["id"] == "sable":
        wind += game.island.gust(global_position, game.elapsed)
    if not sprinting:
        stamina = minf(STAMINA, stamina + delta)
        spent = spent and stamina < STAMINA
    relic_wait = maxf(0.0, relic_wait - delta)
    if relic_time > 0.0:
        relic_time -= delta
        if relic_time <= 0.0:
            _relic_over()
    _past_wait -= delta
    if _past_wait <= 0.0:
        _past_wait = 0.1
        _past.append([health, shield, global_position, state])
        if _past.size() > 41:
            _past.pop_front()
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


# Debout sur la baleine : on marche sur la selle, on saute quand on veut.
func board(seat: Vector2) -> void:
    state = "baleine"
    _rescue = true
    _seat = seat
    velocity = Vector3.ZERO


func _ride(delta: float, direction: Vector3, jump: bool) -> void:
    var whale: Node3D = game.whale
    var local := whale.global_basis.inverse() * direction.limit_length(1.0)
    _seat += Vector2(local.x, local.z) * SPEED * delta
    var deck: Vector2 = whale.DECK
    var reach := (_seat / deck).length()
    if reach > 1.0:
        _seat /= reach
    velocity = direction.limit_length(1.0) * SPEED
    global_position = whale.global_transform * Vector3(_seat.x, whale.DECK_Y, _seat.y)
    if (jump and whale.travelled > whale.FIRST_CALL) or whale.travelled > whale.LAST_CALL:
        # Grand saut vers l'extérieur, en piqué
        state = "chute"
        velocity = whale.direction() * whale.SPEED * 0.7 + whale.global_basis.x * signf(_seat.x + 0.01) * 9.0 + Vector3.UP * 7.0
        global_position += Vector3(0, 0.3, 0)
        play("dash")


# En l'air, SAUT passe du vol plané au piqué et inversement.
func _fly(delta: float, direction: Vector3, jump: bool) -> void:
    var gliding := state == "plane"
    var below := raycast(global_position, global_position + Vector3.DOWN * 260.0, 1)
    altitude = global_position.y - below["position"].y if not below.is_empty() else 260.0
    if jump:
        if not gliding:
            _open_glider()
        elif altitude > OPENING + 6.0:
            state = "chute"
            model.glider.fold()
            play("dash")
    elif not gliding and altitude < OPENING or not gliding and global_position.y < 6.0:
        _open_glider()
    gliding = state == "plane"
    var flat := Vector3(velocity.x, 0, velocity.z).move_toward(direction.limit_length(1.0) * (GLIDE_SPEED if gliding else DIVE_SPEED), delta * (24.0 if gliding else 16.0))
    var fall := GLIDE_FALL if gliding else DIVE_FALL
    velocity = Vector3(flat.x, move_toward(velocity.y, fall, delta * (75.0 if gliding else 26.0)), flat.z)
    # Tombé à côté de l'île en sautant de la baleine : le vent te remonte
    if _rescue and below.is_empty() and global_position.y < 16.0:
        _rescue = false
        _gust = 3.0
        _open_glider()
        play("vent")
    if _gust > 0.0:
        _gust = _gust - delta if global_position.y < 52.0 else 0.0
        var home := -Vector3(global_position.x, 0, global_position.z).normalized() * 16.0 * clampf((global_position.y - 20.0) / 10.0, 0.0, 1.0)
        velocity = Vector3(home.x, 24.0, home.z)
    if is_on_floor():
        state = "sol"
        _rescue = false
        _gust = 0.0
        altitude = 0.0
        model.glider.fold()


func _open_glider() -> void:
    state = "plane"
    model.glider.deploy()
    play("planeur")


func _walk(delta: float, direction: Vector3, jump: bool) -> void:
    _dash_time = maxf(0.0, _dash_time - delta)
    _push = _push.move_toward(Vector3.ZERO, delta * 30.0)
    # Sprint : vers l'avant, sans viser ni tirer, tant qu'il reste du souffle
    var ahead := -global_basis.z.dot(direction)
    sprinting = sprint_wish and not spent and stamina > 0.0 and ahead > 0.45 and use_time < 0.0 and not aiming and _calm <= 0.0 and not guarding()
    var speed: float = SPEED
    if sprinting:
        speed = SPRINT
        stamina -= delta
        if stamina <= 0.0:
            stamina = 0.0
            spent = true
            sprinting = false
            winded()
    elif use_time >= 0.0:
        speed = 3.0
    elif aiming or guarding():
        speed = 3.5
    speed *= soil["speed"] * (1.2 if veiled() else 1.0)
    var target := direction.limit_length(1.0) * speed + Vector3(wind.x, 0, wind.z)
    var flat := Vector3(velocity.x, 0, velocity.z)
    var control: float = 65.0 * soil["grip"]
    if not is_on_floor():
        # L'élan du grappin et des tremplins est conservé en l'air
        control = 9.0 if flat.length() > speed * 1.1 else 28.0
    flat = flat.move_toward(target, control * delta)
    if _dash_time > 0.0:
        flat = _dash_dir * 15.0
    velocity = Vector3(flat.x, velocity.y - GRAVITY * soil["gravity"] * delta + wind.y * delta * 4.0, flat.z)
    if is_on_floor():
        if jump:
            velocity.y = JUMP * soil["jump"] * (1.32 if danger == "gel" else 1.0)
            play("saut")
        for pad in _pads:
            if pad.distance_squared_to(global_position) < 2.6:
                velocity.y = 23.0
                play("tremplin")
        if game.island.hazard(global_position) == "lave":
            # La lave brûle et projette en l'air : on peut toujours en ressortir
            velocity.y = 21.0
            play("tremplin")
            take_damage(6.0, null)
    elif jump and velocity.y < 6.0 and not lifted:
        # Sauter de haut permet de rouvrir le planeur
        if raycast(global_position, global_position + Vector3.DOWN * 9.0, 1).is_empty():
            _open_glider()
    _rise(delta)
    velocity += _push * delta * 10.0


# À bout de souffle (le joueur l'affiche et l'entend).
func winded() -> void:
    pass


# ---------- Reliques ----------

func guarding() -> bool:
    return relic_time > 0.0 and relic.get("id", "") == "egide"


func veiled() -> bool:
    return relic_time > 0.0 and relic.get("id", "") == "voile"


# Active la relique portée. « target » : point visé, pour l'étoile noire.
func use_relic(target: Vector3) -> bool:
    if relic.is_empty() or relic_wait > 0.0 or relic_time > 0.0 or not alive or frozen or state not in ["sol", "grappin"]:
        return false
    var id: String = relic["id"]
    var stats: Dictionary = Reliques.LIST[id]
    var data := {"t": "relique", "i": index, "k": id, "p": global_position, "q": global_position}
    match id:
        "ailes":
            state = "ailes"
            velocity.y = 14.0
            _airtime = 0.0
            _flap = 0.3
            aiming = false
        "comete":
            state = "comete"
            velocity = Vector3(velocity.x, 25.0, velocity.z)
            _airtime = 0.0
            aiming = false
        "sablier":
            if _past.size() < 10:
                return false
            var before: Array = _past[0]
            global_position = before[2]
            health = maxf(health, before[0])
            shield = maxf(shield, before[1])
            velocity = Vector3.ZERO
            state = "sol"
            _past.clear()
            data["q"] = global_position
        "etoile":
            var from := chest()
            var aim := from + (target - from).limit_length(30.0)
            var hit := raycast(from, aim, 1)
            data["q"] = (hit["position"] + hit["normal"] * 1.1 if not hit.is_empty() else aim) + Vector3(0, 0.3, 0)
    cancel()
    relic_wait = stats["wait"] + float(stats["time"])
    relic_time = stats["time"]
    game.tell(data)
    relic_effect(id, data["p"], data["q"])
    return true


# Ce que tout le monde voit et entend.
func relic_effect(id: String, from: Vector3, to: Vector3) -> void:
    var tint: Color = Reliques.LIST[id]["color"] if Reliques.LIST.has(id) else Color.WHITE
    match id:
        "sablier":
            game.show_echo(self, from)
            game.show_burst(from + Vector3(0, 1.1, 0), tint, 18, 4.0)
            game.show_burst(to + Vector3(0, 1.1, 0), tint, 18, 4.0)
            game.sound_at("sablier", to)
        "etoile": game.launch_star(self, chest(), to)
        "impact":
            game.show_slam(to)
            game.sound_at("impact", to)
        _:
            play("relique_" + id)
            game.show_burst(chest(), tint, 14, 4.0)


func _relic_over() -> void:
    relic_time = 0.0
    if state == "ailes":
        _land_wings()


func drop_relic() -> void:
    relic_time = 0.0
    relic_wait = 0.0
    if state in ["ailes", "comete"]:
        state = "sol"


# Vol libre : on va où l'on regarde, SAUT donne un coup d'aile.
func _soar(delta: float, direction: Vector3, jump: bool) -> void:
    _airtime += delta
    _flap = maxf(0.0, _flap - delta)
    var ahead := -global_basis.z.dot(direction)
    var flat := Vector3(velocity.x, 0, velocity.z).move_toward(direction.limit_length(1.0) * 13.5 + Vector3(wind.x, 0, wind.z), delta * 34.0)
    var climb := sin(pitch) * 11.0 * maxf(0.0, ahead) - 1.6
    if global_position.y > 118.0:
        climb = minf(climb, -2.0)
    velocity = Vector3(flat.x, move_toward(velocity.y, climb, delta * 17.0), flat.z)
    if jump and _flap <= 0.0:
        _flap = 0.55
        velocity.y = maxf(velocity.y, 10.5)
        play("aile")
    if is_on_floor() and _airtime > 0.5:
        relic_time = 0.0
        state = "sol"


func _land_wings() -> void:
    state = "sol"
    if raycast(global_position, global_position + Vector3.DOWN * 7.0, 1).is_empty():
        _open_glider()


# Bond, puis chute de météore.
func _comet(delta: float, direction: Vector3) -> void:
    _airtime += delta
    var fast := 7.0 if _airtime < 0.6 else 15.0
    var flat := Vector3(velocity.x, 0, velocity.z).move_toward(direction.limit_length(1.0) * fast, delta * 60.0)
    velocity = Vector3(flat.x, move_toward(velocity.y, 0.0, delta * 34.0) if _airtime < 0.6 else move_toward(velocity.y, -46.0, delta * 190.0), flat.z)
    if is_on_floor() and _airtime > 0.3:
        state = "sol"
        relic_time = 0.0
        velocity = Vector3.ZERO
        game.tell({"t": "relique", "i": index, "k": "impact", "p": global_position, "q": global_position})
        relic_effect("impact", global_position, global_position)
        for other in game.fighters.duplicate():
            if not hostile(other) or not other.alive:
                continue
            var offset: Vector3 = other.global_position - global_position
            if offset.length() < SLAM_RADIUS:
                var force := 1.0 - 0.6 * offset.length() / SLAM_RADIUS
                offset.y = 0.0
                other.push(offset.normalized() * 14.0 * force)
                var dealt: float = other.take_damage(SLAM_DAMAGE * force * power, self)
                landed_hit(other, dealt, false, other.chest())
    elif _airtime > 3.2:
        relic_time = 0.0
        _open_glider()


# La relique se voit sur le personnage : ailes, miroir, masque…
func _show_relic(delta: float) -> void:
    var id: String = relic.get("id", "")
    if id != _worn_id:
        _worn_id = id
        model.strip()
        _worn = null
        if id != "":
            _worn = Worn.new()
            var spot: Array = _worn.build(id)
            model.attach(_worn, spot[0], Transform3D(Basis.IDENTITY, spot[1]))
            _worn.dome_on(self)
    if _worn:
        _worn.active = relic_time > 0.0
        _worn.update(delta)
    model.guard = 1.0 if guarding() else 0.0
    if veiled() != _veiled:
        _veiled = veiled()
        model.cloak(Reliques.veil(0.55 if hostile_to_me() == false else 0.14) if _veiled else null)


func hostile_to_me() -> bool:
    return game.player != self and game.player.team != team


# Colonnes de vent : elles portent jusqu'en haut, même sans grappin.
func _rise(delta: float) -> void:
    lifted = false
    for lift in _lifts:
        var foot: Vector3 = lift["pos"]
        var offset := global_position - foot
        if absf(offset.x) > 1.7 or absf(offset.z) > 1.7 or offset.y < -0.6 or global_position.y > lift["top"] or Vector2(offset.x, offset.z).length() > 1.7:
            continue
        lifted = true
        velocity.y = move_toward(velocity.y, clampf((lift["top"] - global_position.y) * 4.0, 1.5, 10.0), delta * 60.0)
        if _lift_sound <= 0.0:
            _lift_sound = 2.5
            play("vent")
        return


func dash(direction: Vector3) -> void:
    if dash_wait > 0.0 or state != "sol" or not alive or frozen:
        return
    dash_wait = DASH_COOLDOWN
    _dash_time = 0.2
    direction.y = 0.0
    _dash_dir = direction.normalized() if direction.length() > 0.1 else -global_basis.z
    play("dash")


func hook(target: Vector3) -> bool:
    if hooks <= 0 or state != "sol" or not alive or frozen:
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
    var stuck := _hook_time > 0.4 and real_speed() < 4.0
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
    game.tell({"t": "onde", "i": index})
    for other in game.fighters.duplicate():
        if not hostile(other) or not other.alive:
            continue
        var offset: Vector3 = other.global_position - global_position
        if offset.length() < WAVE_RADIUS:
            offset.y = 0.0
            other.push(offset.normalized() * 13.0)
            var dealt: float = other.take_damage(12.0 * power, self)
            landed_hit(other, dealt, false, other.chest())


# Forge céleste : pont, rempart ou pilier de lumière.
func build(kind: String) -> bool:
    if not alive or frozen or state != "sol" or _build_wait > 0.0 or energy < Piece.COST:
        return false
    var forward := -global_basis.z
    var turn := Basis(Vector3.UP, atan2(-forward.x, -forward.z))
    var xf := Transform3D(turn, global_position)
    var height := Piece.PILLAR
    match kind:
        "pont":
            # La pente suit le regard : monter, à plat ou descendre
            var slope := 0.0
            if pitch > 0.16:
                slope = 0.6
            elif pitch < -0.62:
                slope = -0.5
            xf = Transform3D(turn * Basis(Vector3.RIGHT, slope), global_position + Vector3(0, 0.03, 0))
        "rempart":
            var spot := global_position + forward * 2.3
            var hit := raycast(spot + Vector3(0, 1.4, 0), spot + Vector3(0, -2.6, 0), 1)
            xf.origin = Vector3(spot.x, hit["position"].y - 0.08 if not hit.is_empty() else global_position.y - 0.1, spot.z)
        "pilier":
            # Sous un plafond, le pilier s'arrête plus bas
            var roof := raycast(global_position + Vector3(0, 0.5, 0), global_position + Vector3(0, Piece.PILLAR + 2.2, 0), 1)
            if not roof.is_empty():
                height = roof["position"].y - global_position.y - 2.05
            if height < 0.8:
                return false
            velocity.y = 0.0
    energy -= Piece.COST
    _build_wait = 0.28
    cancel()
    game.build(self, kind, xf, height)
    return true


func push(force: Vector3) -> void:
    _push = force
    velocity.y = 6.5


# À appeler juste avant d'avancer : retient d'où l'on part.
func _mark_step() -> void:
    var now := Engine.get_physics_frames()
    _span = clampi(now - _mark, 1, 3)
    _mark = now
    _was = global_position
    _was_turn = rotation.y


# Qualité fluide, à chaque image : place le personnage entre ses deux dernières positions.
# « part » : avancée de l'image entre deux pas de calcul, 1 pour montrer la position exacte.
func present(delta: float, part: float) -> void:
    if not alive:
        return
    var far: float = game.camera_position().distance_to(global_position)
    var left := 0.0
    if part < 1.0 and far < 70.0:
        left = 1.0 - minf(1.0, (Engine.get_physics_frames() - _mark + part) / _span)
    var gap := global_position - _was
    if left <= 0.0 or gap.length_squared() > 30.0:
        # Arrivé, ou déplacé d'un coup : aucun glissement
        if model.position != Vector3.ZERO or model.rotation.y != 0.0:
            model.position = Vector3.ZERO
            model.rotation.y = 0.0
    else:
        model.position = global_basis.inverse() * gap * -left
        model.rotation.y = 0.0 if game.player == self else -angle_difference(_was_turn, rotation.y) * left
    _pose(delta, far)


# Là où on voit le personnage à cet instant.
func shown() -> Vector3:
    return model.global_position


func _animate(delta: float) -> void:
    if not game.light:
        _pose(delta, game.camera_position().distance_to(global_position))


func _pose(delta: float, far: float) -> void:
    _draw_rope()
    # Les personnages lointains sont animés moins souvent
    _skipped += delta
    if _skipped < game.rhythm(self, far) - 0.004:
        return
    model.move = global_basis.inverse() * velocity
    model.on_floor = grounded()
    model.carry = Vector3.ZERO
    if state == "baleine" and game.whale:
        var way: Vector2 = Vector2.from_angle(game.whale.angle) * game.whale.SPEED * _skipped
        model.carry = Vector3(way.x, 0, way.y)
    model.pose = "sol" if state == "baleine" else state
    model.sprint = 1.0 if sprinting else 0.0
    model.slope = global_basis.inverse() * get_floor_normal() if simulated and is_on_floor() and state == "sol" else Vector3.UP
    model.pitch = pitch
    model.emote = emote
    model.aiming = 1.0 if aiming or _alert > 0.0 else 0.0
    var held := item()
    model.reload = reload_time / float(Items.WEAPONS[held["id"]]["reload"]) if reload_time >= 0.0 else -1.0
    model.using = use_time / float(Items.HEALS[held["id"]]["time"]) if use_time >= 0.0 else -1.0
    _show_relic(_skipped)
    model.update(_skipped)
    _skipped = 0.0
    if model.steps != _steps:
        _steps = model.steps
        if far < 26.0 and state == "sol":
            game.footstep(self, model.step_at, sprinting)


func grounded() -> bool:
    return is_on_floor() or state == "baleine"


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
    if loot["type"] == "relique":
        if not relic.is_empty():
            return false
        relic = loot
        return true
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
    if loot["type"] == "relique":
        var worn := relic
        drop_relic()
        relic = loot
        return worn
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
    if not alive or frozen or state in ["chute", "plane", "baleine", "comete"] or fire_wait > 0.0:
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
    fire_wait = float(stats["delay"]) + minf(fire_wait, 0.0)
    _calm = 0.45
    if veiled():
        relic_time = 0.0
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
    var ends := PackedVector3Array()
    var muzzle := model.muzzle()
    for p in stats["pellets"]:
        var dir := (forward + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * spread).normalized()
        var hit := raycast(from, from + dir * reach, 3)
        var end: Vector3 = hit.get("position", from + dir * reach)
        if p % 2 == 0:
            ends.append(end)
            game.show_tracer(muzzle, end, Items.RARITY[held["rarity"]]["color"])
        if hit.is_empty():
            continue
        var victim: Node3D = hit["collider"]
        if victim is Piece:
            hits[victim] = [hits.get(victim, [0.0])[0] + float(stats["damage"]) * 1.6, false, end]
            continue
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
    game.tell({"t": "tir", "i": index, "a": held["id"], "r": held["rarity"], "f": ends})
    for victim: Node3D in hits:
        if victim is Piece:
            game.show_burst(hits[victim][2], Color(0.7, 0.97, 1.0), 5, 2.5)
            game.hurt_piece(victim, hits[victim][0])
            continue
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
    if from and from != self and guarding():
        var side: Vector3 = from.global_position - global_position
        if Vector3(side.x, 0, side.z).normalized().dot(-global_basis.z) > 0.15:
            # Égide : le tir repart d'où il vient
            if _worn:
                _worn.struck()
            game.sound_at("reflet", chest())
            game.show_tracer(chest() - global_basis.z, from.chest(), Color(0.5, 0.95, 1.0))
            if amount > 3.0:
                from.take_damage(amount * 0.6, self)
            return 0.0
    var absorbed := minf(shield, amount)
    # La zone et les chutes ignorent le bouclier
    if from == null:
        absorbed = 0.0
    shield -= absorbed
    health -= amount - absorbed
    _peace = 0.0
    if from:
        model.flinch(from.global_position)
    was_hit(from)
    if health <= 0.0:
        vanish()
        died.emit(self, from)
    return amount


func vanish() -> void:
    health = 0.0
    alive = false
    collision_layer = 0
    visible = false
    _rope.visible = false
    relic_time = 0.0
    if _worn:
        _worn.active = false
        _worn.update(9.0)
    cancel()
    set_physics_process(false)
    game.show_burst(chest(), Color(0.4, 0.95, 1.0), 22, 6.0)


func was_hit(_from: Node3D) -> void:
    pass
