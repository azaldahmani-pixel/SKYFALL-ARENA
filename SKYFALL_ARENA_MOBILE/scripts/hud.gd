extends Control
# Interface : vie, mini-carte, viseur, commandes tactiles et écran de fin.

const CYAN := Color(0.3, 0.88, 1.0)
const LOOK_SPEED := 0.0055

var game: Node3D
var touch := false
var stick := Vector2.ZERO
var firing := false
var hurt := 0.0

var _fingers := {}
var _stick_origin := Vector2.ZERO
var _hit_time := 0.0
var _hit_kill := false
var _toast := ""
var _toast_time := 0.0
var _feed: Array[Dictionary] = []
var _end: Control


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    touch = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
    if not touch:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    toast("Choisis où atterrir !")


func buttons() -> Dictionary:
    var s := size
    return {
        "tir": [Vector2(s.x - 125, s.y - 135), 68.0],
        "saut": [Vector2(s.x - 265, s.y - 80), 46.0],
        "dash": [Vector2(s.x - 285, s.y - 195), 44.0],
        "onde": [Vector2(s.x - 185, s.y - 270), 44.0],
    }


func _input(event: InputEvent) -> void:
    if not touch or _end:
        return
    if event is InputEventScreenTouch:
        if event.pressed:
            _press(event.index, event.position)
        else:
            _release(event.index)
    elif event is InputEventScreenDrag and _fingers.has(event.index):
        if _fingers[event.index] == "stick":
            stick = ((event.position - _stick_origin) / 80.0).limit_length(1.0)
        else:
            game.player.look(event.relative * LOOK_SPEED)


func _press(index: int, pos: Vector2) -> void:
    var all := buttons()
    for id: String in all:
        if pos.distance_to(all[id][0]) < all[id][1] * 1.15:
            _fingers[index] = id
            if id == "tir":
                firing = true
            else:
                game.player.ability(id)
            return
    if pos.x < size.x * 0.42 and not _fingers.values().has("stick"):
        _fingers[index] = "stick"
        _stick_origin = pos
    else:
        _fingers[index] = "vue"


func _release(index: int) -> void:
    var role: String = _fingers.get(index, "")
    _fingers.erase(index)
    if role == "stick":
        stick = Vector2.ZERO
    elif role == "tir":
        firing = false


func toast(text: String) -> void:
    _toast = text
    _toast_time = 2.5


func feed(text: String) -> void:
    _feed.append({"text": text, "time": 5.0})
    if _feed.size() > 4:
        _feed.pop_front()


func show_hit(kill: bool) -> void:
    _hit_time = 0.35 if kill else 0.15
    _hit_kill = kill


func _process(delta: float) -> void:
    hurt = maxf(0.0, hurt - delta * 2.5)
    _hit_time = maxf(0.0, _hit_time - delta)
    _toast_time = maxf(0.0, _toast_time - delta)
    for entry in _feed:
        entry["time"] -= delta
    _feed = _feed.filter(func(entry: Dictionary) -> bool: return entry["time"] > 0.0)
    queue_redraw()


func _text(pos: Vector2, text: String, font_size: int, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, width := 500.0) -> void:
    var font := ThemeDB.fallback_font
    if align == HORIZONTAL_ALIGNMENT_CENTER:
        pos.x -= width / 2.0
    elif align == HORIZONTAL_ALIGNMENT_RIGHT:
        pos.x -= width
    draw_string_outline(font, pos, text, align, width, font_size, 5, Color(0.01, 0.03, 0.1, 0.8))
    draw_string(font, pos, text, align, width, font_size, color)


func _bar(pos: Vector2, value: float, color: Color, label: String) -> void:
    draw_rect(Rect2(pos, Vector2(260, 20)), Color(0.02, 0.05, 0.14, 0.7))
    draw_rect(Rect2(pos, Vector2(260 * value / 100.0, 20)), color)
    _text(pos + Vector2(8, 16), "%s %d" % [label, ceili(value)], 15)


func _draw() -> void:
    var player: Node3D = game.player
    var center := size / 2.0
    if hurt > 0.0:
        draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.1, 0.25, hurt * 0.22))
    if player.alive and not game.finished:
        if game.is_outside(player.global_position):
            draw_rect(Rect2(Vector2.ZERO, size), Color(0.5, 0.1, 1.0, 0.16))
            _text(Vector2(center.x, 150), "HORS ZONE !", 30, Color(1, 0.4, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
        _crosshair(center)
        var base := Vector2(24, 24)
        _bar(base, player.shield, Color(0.2, 0.5, 1.0), "BOUCLIER")
        _bar(base + Vector2(0, 26), player.health, Color(0.15, 0.75, 0.42) if player.health > 30 else Color(0.95, 0.25, 0.35), "VIE")
        _text(base + Vector2(0, 74), player.WEAPONS[player.weapon]["name"], 20, player.WEAPONS[player.weapon]["color"])
        if touch:
            _touch_controls(player)
        else:
            _cooldown_text(Vector2(24, size.y - 50), "SHIFT  Dash", player.dash_wait)
            _cooldown_text(Vector2(24, size.y - 24), "E  Onde de choc", player.wave_wait)
    _minimap(player)
    var state := "Zone : %d s" % ceili(game.zone_wait)
    if game.shrinking:
        state = "Rétrécit : %d s" % ceili(game.zone_wait)
    _text(Vector2(size.x - 24, 210), state, 17, Color(0.8, 0.65, 1.0), HORIZONTAL_ALIGNMENT_RIGHT)
    _text(Vector2(size.x - 24, 234), "En vie : %d    Élims : %d" % [game.alive_count(), player.kills], 17, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
    for i in _feed.size():
        _text(Vector2(size.x - 24, 264 + i * 22), _feed[i]["text"], 15, Color(0.8, 0.9, 1.0), HORIZONTAL_ALIGNMENT_RIGHT)
    if _toast_time > 0.0 and not _end:
        _text(Vector2(center.x, 105), _toast, 28, Color(CYAN, minf(1.0, _toast_time * 2.0)), HORIZONTAL_ALIGNMENT_CENTER, 700)


func _crosshair(center: Vector2) -> void:
    for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
        draw_line(center + dir * 6, center + dir * 14, Color.WHITE, 2.0)
    if _hit_time > 0.0:
        var color := Color(1, 0.25, 0.35) if _hit_kill else CYAN
        for dir: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
            draw_line(center + dir * 9, center + dir * 18, color, 3.0)


func _cooldown_text(pos: Vector2, label: String, wait: float) -> void:
    if wait > 0.0:
        _text(pos, "%s : %d s" % [label, ceili(wait)], 17, Color(0.6, 0.65, 0.75))
    else:
        _text(pos, label + " : PRÊT", 17, CYAN)


func _touch_controls(player: Node3D) -> void:
    var origin := _stick_origin if _fingers.values().has("stick") else Vector2(150, size.y - 150)
    draw_circle(origin, 80, Color(0.1, 0.35, 0.55, 0.3))
    draw_arc(origin, 80, 0, TAU, 40, Color(CYAN, 0.6), 2.0)
    draw_circle(origin + stick * 80.0, 32, Color(CYAN, 0.7))
    var labels := {"tir": "FEU", "saut": "SAUT", "dash": "DASH", "onde": "ONDE"}
    var waits := {"dash": player.dash_wait, "onde": player.wave_wait}
    var all := buttons()
    for id: String in all:
        var pos: Vector2 = all[id][0]
        var radius: float = all[id][1]
        var wait: float = waits.get(id, 0.0)
        draw_circle(pos, radius, Color(0.05, 0.25, 0.45, 0.35 if wait > 0.0 else 0.6))
        draw_arc(pos, radius, 0, TAU, 40, Color(CYAN, 0.35 if wait > 0.0 else 0.9), 2.5)
        var label: String = str(ceili(wait)) if wait > 0.0 else labels[id]
        _text(pos + Vector2(0, 7), label, 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 120)


func _minimap(player: Node3D) -> void:
    var radius := 82.0
    var center := Vector2(size.x - radius - 24, radius + 20)
    var ratio := radius / 100.0
    draw_circle(center, radius, Color(0.02, 0.06, 0.16, 0.75))
    draw_circle(center, 88 * ratio, Color(0.12, 0.42, 0.42, 0.9))
    draw_circle(center + game.island.CITY * ratio, 24 * ratio, Color(0.3, 0.38, 0.55))
    draw_circle(center + game.island.RUINS * ratio, 18 * ratio, Color(0.6, 0.57, 0.45))
    draw_circle(center + game.island.FOREST * ratio, 27 * ratio, Color(0.06, 0.28, 0.28))
    draw_circle(center, 5, CYAN)
    draw_arc(center + game.zone_center * ratio, game.zone_radius * ratio, 0, TAU, 48, Color(0.75, 0.4, 1.0), 2.0)
    draw_arc(center + game.next_center * ratio, game.next_radius * ratio, 0, TAU, 48, Color.WHITE, 1.0)
    if player.alive:
        var pos := center + Vector2(player.global_position.x, player.global_position.z) * ratio
        var dir := Vector2(-sin(player.rotation.y), -cos(player.rotation.y))
        var side := dir.orthogonal()
        draw_colored_polygon(PackedVector2Array([pos + dir * 9, pos - dir * 5 + side * 5, pos - dir * 5 - side * 5]), Color(1, 0.9, 0.3))


func show_end(won: bool, place: int) -> void:
    if _end:
        return
    stick = Vector2.ZERO
    firing = false
    _fingers.clear()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _end = CenterContainer.new()
    _end.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_end)
    var panel := PanelContainer.new()
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.02, 0.05, 0.15, 0.88)
    style.border_color = CYAN if won else Color(1, 0.3, 0.45)
    style.set_border_width_all(2)
    style.set_corner_radius_all(14)
    style.set_content_margin_all(34)
    panel.add_theme_stylebox_override("panel", style)
    _end.add_child(panel)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 14)
    panel.add_child(box)
    _label(box, "VICTOIRE !" if won else "ÉLIMINÉ", 46, style.border_color)
    _label(box, "Place : %d / %d     Éliminations : %d" % [place, game.fighters.size(), game.player.kills], 22, Color.WHITE)
    _button(box, "REJOUER", func() -> void: get_tree().reload_current_scene())
    _button(box, "LOBBY", func() -> void: get_tree().change_scene_to_file("res://scenes/Main.tscn"))


func _label(box: Control, text: String, font_size: int, color: Color) -> void:
    var label := Label.new()
    label.text = text
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    box.add_child(label)


func _button(box: Control, text: String, action: Callable) -> void:
    var button := Button.new()
    button.text = text
    button.custom_minimum_size = Vector2(320, 62)
    button.add_theme_font_size_override("font_size", 22)
    button.pressed.connect(action)
    box.add_child(button)
