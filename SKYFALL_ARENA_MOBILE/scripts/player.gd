extends "res://scripts/fighter.gd"
# Joueur : caméra troisième personne, visée, clavier/souris et tactile.

const Save := preload("res://scripts/save.gd")
const AIM_ASSIST := 0.075

var hud: Control
var camera := Camera3D.new()
var yaw := 0.0
var hook_target := Vector3.INF
var focus: Node3D

var _rig := Node3D.new()
var _arm := SpringArm3D.new()
var _jump := false
var _shake := 0.0
var _kick := 0.0
var _boom := 4.4
var _was_firing := false


func _ready() -> void:
    _rig.top_level = true
    add_child(_rig)
    _arm.collision_mask = 1
    _arm.margin = 0.25
    _arm.spring_length = 4.4
    var probe := SphereShape3D.new()
    probe.radius = 0.2
    _arm.shape = probe
    _rig.add_child(_arm)
    camera.far = 900.0
    _arm.add_child(camera)
    camera.make_current()
    focus = self


func scoped() -> bool:
    return alive and aiming and item().get("id", "") == "sniper" and state == "sol"


func look(amount: Vector2) -> void:
    amount *= float(Save.data["sens"]) * clampf(camera.fov / 72.0, 0.25, 1.0)
    yaw -= amount.x
    pitch = clampf(pitch - amount.y, -1.35, 1.2)


func _unhandled_input(event: InputEvent) -> void:
    if hud.touch or game.finished:
        return
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        look(event.relative * 0.0026)
    elif event is InputEventMouseButton and event.pressed:
        if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
            fire_wait = 0.25
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
        if event.button_index == MOUSE_BUTTON_WHEEL_UP:
            cycle(-1)
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            cycle(1)
        elif event.button_index == MOUSE_BUTTON_MIDDLE:
            ability("grappin")
        elif event.button_index == MOUSE_BUTTON_XBUTTON1:
            ability("dash")
        elif event.button_index == MOUSE_BUTTON_XBUTTON2:
            ability("relique")
    elif event is InputEventKey and event.pressed and not event.echo:
        match event.physical_keycode:
            KEY_SPACE: ability("saut")
            KEY_G: ability("dash")
            KEY_T: ability("relique")
            KEY_Q: ability("grappin")
            KEY_F: ability("onde")
            KEY_R: ability("recharge")
            KEY_E: ability("action")
            KEY_C: ability("pont")
            KEY_V: ability("rempart")
            KEY_X: ability("pilier")
            KEY_M: hud.big_map = not hud.big_map
            KEY_1, KEY_2, KEY_3, KEY_4, KEY_5: select(event.physical_keycode - KEY_1)
            KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func ability(id: String) -> void:
    if not alive or game.finished:
        return
    match id:
        "saut": _jump = true
        "dash": dash(_direction())
        "onde": shock_wave()
        "relique":
            if use_relic(_aim_point(false)):
                _shake = minf(1.0, _shake + 0.3)
                _notify(Save.progress("reliques"))
            elif relic.is_empty():
                hud.toast("Aucune relique : cherche un sanctuaire")
        "recharge": reload()
        "action": game.interact(self)
        "pont", "rempart", "pilier":
            if build(id):
                _shake = minf(1.0, _shake + 0.15)
                _notify(Save.progress("forge"))
            elif energy < Piece.COST and state == "sol":
                hud.toast("Énergie de forge insuffisante")
        "viser": aiming = not aiming and item()["type"] == "arme"
        "grappin":
            if hook(_aim_point(true)):
                _notify(Save.progress("grappin"))


func winded() -> void:
    hud.toast("À bout de souffle")
    play("souffle")


func _notify(text: String) -> void:
    if text != "":
        hud.toast(text)


func _direction() -> Vector3:
    var input: Vector2 = hud.stick
    # Touches physiques : ZQSD sur un clavier français, WASD sur un clavier anglais.
    input.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
    input.y += float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
    return Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y).limit_length(1.0)


func _physics_process(delta: float) -> void:
    _mark_step()
    if game.finished:
        aiming = false
        emote = "victoire"
        move(delta, Vector3.ZERO, false)
        return
    rotation.y = yaw
    var firing: bool = hud.firing
    if not hud.touch:
        var active := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
        firing = active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
        aiming = active and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and item()["type"] == "arme" and state in ["sol", "grappin", "ailes"]
    sprint_wish = hud.sprint if hud.touch else Input.is_physical_key_pressed(KEY_SHIFT)
    if firing:
        # Les armes non automatiques demandent un appui par tir, sauf au tactile
        var auto: bool = item()["type"] == "arme" and Items.WEAPONS[item()["id"]]["auto"]
        if auto or hud.touch or not _was_firing or fire_wait <= 0.0 and item().get("id", "") == "pompe":
            trigger(_aim_point(false))
    _was_firing = firing
    move(delta, _direction(), _jump)
    _jump = false
    _scan_hook()


# Tourne tout de suite avec le regard, sans attendre le prochain calcul.
func present(delta: float, part: float) -> void:
    if alive and not game.finished:
        rotation.y = yaw
    super(delta, part)


# Appelé par la partie à chaque image, même après l'élimination.
func update_camera(delta: float) -> void:
    if not is_instance_valid(focus):
        focus = self
    var zoom := scoped()
    var target_fov := 74.0
    var length := 4.3
    var side := 0.62
    var height := 1.72
    if state == "chute" and focus == self:
        # Plus on tombe vite, plus le champ de vision s'ouvre
        target_fov = lerpf(76.0, 96.0, clampf(-velocity.y / 44.0, 0.0, 1.0))
        length = 5.6
        _shake = maxf(_shake, clampf(-velocity.y / 44.0, 0.0, 1.0) * 0.16)
    elif state == "baleine" and focus == self:
        target_fov = 80.0
        length = 9.0
        height = 2.6
    elif state == "plane" and focus == self:
        length = 7.5
        height = 2.2
    elif state == "grappin":
        target_fov = 84.0
    elif state == "ailes" and focus == self:
        target_fov = 86.0
        length = 6.6
        height = 2.0
    elif state == "comete" and focus == self:
        target_fov = 92.0
        length = 7.0
    elif sprinting and focus == self:
        target_fov = 82.0
        length = 4.7
    elif aiming and alive:
        target_fov = Items.WEAPONS[item()["id"]]["zoom"]
        length = 0.0 if zoom else 2.1
        side = 0.0 if zoom else 0.55
    if focus != self:
        side = 0.0
    if game.finished and alive:
        yaw += delta * 0.4
        length = 3.4
        side = 0.0
        pitch = lerpf(pitch, -0.08, delta * 3.0)
        height = 1.3
    var k := 1.0 - exp(-delta * 14.0)
    camera.fov = lerpf(camera.fov, target_fov, k if not zoom else 1.0 - exp(-delta * 24.0))
    _arm.spring_length = lerpf(_arm.spring_length, length, k)
    _arm.position.x = lerpf(_arm.position.x, side, k)
    _rig.global_position = focus.shown() + Vector3(0, height, 0)
    _shake = maxf(0.0, _shake - delta * 3.0)
    _kick = lerpf(_kick, 0.0, 1.0 - exp(-delta * 9.0))
    var shake := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * 0.012
    _rig.rotation = Vector3(0, yaw + shake.x + (PI if game.finished and alive else 0.0), 0)
    _arm.rotation.x = pitch + shake.y + _kick
    if game.light:
        # Le recul contre les murs est calculé trente fois par seconde : on l'adoucit
        var reach := _arm.get_hit_length()
        _boom = lerpf(_boom, reach, 1.0 - exp(-delta * (45.0 if reach < _boom else 20.0)))
        camera.position.z = _boom
    model.visible = not zoom or _arm.get_hit_length() > 1.0


func shake(amount: float) -> void:
    _shake = clampf(_shake + amount, 0.0, 1.0)


func shoot(target: Vector3, extra_spread: float) -> void:
    var before: int = item()["ammo"]
    super(target, extra_spread)
    if item()["ammo"] < before:
        var kick: float = Items.WEAPONS[item()["id"]]["kick"]
        _kick += kick * 0.012
        pitch = minf(1.2, pitch + kick * 0.0022)
        _shake = minf(1.0, _shake + kick * 0.25)


func _scan_hook() -> void:
    hook_target = Vector3.INF
    if hooks <= 0 or state != "sol":
        return
    var from := camera.global_position
    var dir := -camera.global_basis.z
    from += dir * from.distance_to(_rig.global_position)
    var hit := raycast(from, from + dir * HOOK_RANGE, 1)
    if not hit.is_empty() and chest().distance_to(hit["position"]) > 3.0:
        hook_target = hit["position"]


func _aim_point(hooking: bool) -> Vector3:
    var dir := -camera.global_basis.z
    # Départ au niveau du joueur pour ignorer ce qui est entre lui et la caméra
    var from := camera.global_position + dir * camera.global_position.distance_to(_rig.global_position)
    var hit := raycast(from, from + dir * 260.0, 1 if hooking else 3)
    if hud.touch and not hooking and not (hit and hit["collider"].has_method("take_damage")):
        var best := AIM_ASSIST if not scoped() else 0.02
        var target: Node3D = null
        for other in game.fighters:
            if not hostile(other) or not other.alive or other.veiled():
                continue
            var angle: float = dir.angle_to(other.chest() - from)
            if angle < best and can_see(other):
                best = angle
                target = other
        if target:
            return target.chest()
    return hit.get("position", from + dir * 260.0)


func landed_hit(victim: Node3D, amount: float, head: bool, at: Vector3) -> void:
    if amount <= 0.0:
        return
    hud.show_hit(at, amount, head, not victim.alive, victim.shield > 0.0)
    game.play_ui("tete" if head else "touche")
    if head:
        _notify(Save.progress("tetes"))


func take_damage(amount: float, from: Node3D) -> float:
    var before := alive
    var dealt := super(amount, from)
    if before and not alive:
        aiming = false
    return dealt


func was_hit(from: Node3D) -> void:
    hud.hurt = 1.0
    _shake = minf(1.0, _shake + 0.4)
    # Se faire toucher interrompt les soins
    if from:
        use_time = -1.0
        hud.hit_from(from.global_position)
        game.play_ui("degat")
