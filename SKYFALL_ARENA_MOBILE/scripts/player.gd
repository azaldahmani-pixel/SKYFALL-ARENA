extends "res://scripts/fighter.gd"
# Joueur : caméra troisième personne, clavier/souris et tactile.

const AIM_ASSIST := 0.07

var hud: Control
var camera := Camera3D.new()
var pitch := -0.25
var _arm := SpringArm3D.new()
var _jump := false


func _ready() -> void:
    _arm.position = Vector3(0.65, 1.75, 0)
    _arm.spring_length = 4.6
    _arm.collision_mask = 1
    _arm.margin = 0.2
    _arm.add_excluded_object(get_rid())
    add_child(_arm)
    camera.fov = 72.0
    camera.far = 450.0
    _arm.add_child(camera)
    camera.make_current()


func look(amount: Vector2) -> void:
    rotation.y -= amount.x
    pitch = clampf(pitch - amount.y, -1.25, 0.9)


func _unhandled_input(event: InputEvent) -> void:
    if hud.touch or not alive or game.finished:
        return
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        look(event.relative * 0.0028)
    elif event is InputEventMouseButton and event.pressed:
        if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
            fire_wait = 0.25
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    elif event is InputEventKey and event.pressed and not event.echo:
        match event.physical_keycode:
            KEY_SPACE: _jump = true
            KEY_SHIFT: ability("dash")
            KEY_E: ability("onde")
            KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func ability(id: String) -> void:
    if not alive or game.finished:
        return
    match id:
        "saut": _jump = true
        "dash": dash(_direction())
        "onde": shock_wave()


func _direction() -> Vector3:
    var input: Vector2 = hud.stick
    # Touches physiques : ZQSD sur un clavier français, WASD sur un clavier anglais.
    input.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
    input.y += float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
    return Basis(Vector3.UP, rotation.y) * Vector3(input.x, 0, input.y).limit_length(1.0)


func _physics_process(delta: float) -> void:
    if game.finished:
        dancing = true
        move(delta, Vector3.ZERO, false)
        return
    move(delta, _direction(), _jump)
    _jump = false
    _arm.rotation.x = pitch
    var firing: bool = hud.firing
    if not hud.touch:
        firing = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
    if firing:
        shoot(_aim_point())


func _aim_point() -> Vector3:
    var dir := -camera.global_basis.z
    # Départ au niveau du joueur pour ignorer ce qui est entre lui et la caméra
    var from := camera.global_position + dir * camera.global_position.distance_to(_arm.global_position)
    var hit := raycast(from, from + dir * 140.0, 3)
    if hud.touch and not (hit and hit["collider"].has_method("take_damage")):
        var best := AIM_ASSIST
        var target: Node3D = null
        for other in game.fighters:
            if other == self or not other.alive:
                continue
            var angle: float = dir.angle_to(other.chest() - from)
            if angle < best and can_see(other):
                best = angle
                target = other
        if target:
            return target.chest()
    return hit.get("position", from + dir * 140.0)


func landed_hit(victim: Node3D) -> void:
    hud.show_hit(not victim.alive)
    game.play_ui("touche")


func was_hit(from: Node3D) -> void:
    hud.hurt = 1.0
    if from:
        game.play_ui("degat")
