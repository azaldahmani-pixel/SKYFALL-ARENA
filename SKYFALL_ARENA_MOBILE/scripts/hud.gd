extends Control
# Interface en partie : vie, inventaire, mini-carte, viseur, commandes tactiles, écran de fin.

const Ui := preload("res://scripts/ui.gd")
const Items := preload("res://scripts/items.gd")
const Island := preload("res://scripts/island.gd")
const Piece := preload("res://scripts/piece.gd")
const Net := preload("res://scripts/reseau.gd")
const MINI_SPAN := 230.0      # mètres visibles sur la mini-carte
const FORGE := ["pont", "rempart", "pilier"]
const LOOK_SPEED := 0.0052
const CYAN := Ui.CYAN
const BLUE := Color(0.25, 0.62, 1.0)

var game: Node3D
var touch := false
var stick := Vector2.ZERO
var firing := false
var hurt := 0.0
var big_map := false

var _fingers := {}
var _stick_origin := Vector2.ZERO
var _hit_time := 0.0
var _hit_color := Color.WHITE
var _numbers: Array[Dictionary] = []
var _feed: Array[Dictionary] = []
var _gains: Array[Dictionary] = []
var _hits: Array[Dictionary] = []
var _toast := ""
var _toast_time := 0.0
var _banner := ["", ""]
var _banner_time := 0.0
var _place := ""
var _rule := ""
var _rule_tint := Color.WHITE
var _place_time := 0.0
var _kill := ""
var _kill_time := 0.0
var _action := {}
var _icons := {}
var _map: Texture2D
var _end: Control
var _health_shown := 100.0
var _again: Button
var _wind := 0.0


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    touch = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
    if not touch:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    for id: String in ["pistolet", "pompe", "assaut", "sniper", "kit", "mini", "gros"]:
        _icons[id] = load("res://assets/images/icone_%s.png" % id)
    _map = load("res://assets/images/carte.jpg")


# ---------- Tactile ----------

func buttons() -> Dictionary:
    var s := size
    return {
        "tir": [Vector2(s.x - 135, s.y - 150), 66.0, "FEU"],
        "viser": [Vector2(s.x - 115, s.y - 285), 42.0, "VISER"],
        "saut": [Vector2(s.x - 262, s.y - 82), 46.0, "SAUT"],
        "dash": [Vector2(s.x - 268, s.y - 190), 38.0, "DASH"],
        "grappin": [Vector2(s.x - 222, s.y - 298), 47.0, "GRAPPIN"],
        "onde": [Vector2(s.x - 365, s.y - 135), 36.0, "ONDE"],
        "recharge": [Vector2(s.x - 350, s.y - 235), 32.0, "RECH."],
        "pont": [Vector2(70, s.y - 330), 36.0, "PONT"],
        "rempart": [Vector2(158, s.y - 330), 36.0, "REMPART"],
        "pilier": [Vector2(246, s.y - 330), 36.0, "PILIER"],
    }


func slot_rect(i: int) -> Rect2:
    var w := 78.0
    var y := size.y - 96.0
    if touch:
        return Rect2(size.x / 2.0 - 205 + i * 82.0 - 20.0, y, w, w)
    return Rect2(size.x - 440 + i * 84.0, y, w, w)


func action_rect() -> Rect2:
    return Rect2(size.x / 2.0 - 170, size.y * 0.62, 340, 52)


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
            stick = ((event.position - _stick_origin) / 78.0).limit_length(1.0)
        else:
            game.player.look(event.relative * LOOK_SPEED)


func mini_rect() -> Rect2:
    return Rect2(size.x - 198, 20, 176, 176)


func _press(index: int, pos: Vector2) -> void:
    if big_map or mini_rect().has_point(pos):
        big_map = not big_map
        _fingers[index] = "carte"
        return
    if not _action.is_empty() and action_rect().grow(8).has_point(pos):
        _fingers[index] = "action"
        game.player.ability("action")
        return
    for i in 5:
        if slot_rect(i).has_point(pos):
            _fingers[index] = "slot"
            game.player.select(i)
            return
    var all := buttons()
    var ground: bool = game.player.state in ["sol", "grappin"]
    for id: String in all:
        if not ground and id != "saut":
            continue
        if pos.distance_to(all[id][0]) < all[id][1] * 1.12:
            _fingers[index] = id
            if id == "tir":
                firing = true
            else:
                game.player.ability(id)
            return
    if pos.x < size.x * 0.4 and not _fingers.values().has("stick"):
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


# ---------- Messages ----------

func toast(text: String) -> void:
    _toast = text
    _toast_time = 3.0


func banner(text: String, sub: String) -> void:
    _banner = [text, sub]
    _banner_time = 2.6 if sub != "" else 0.95


func place(text: String, rule := "", tint := Color.WHITE) -> void:
    _rule = rule
    _rule_tint = tint
    _place = text
    _place_time = 3.0


func eliminated(text: String) -> void:
    _kill = text
    _kill_time = 2.4


func gained(item: Dictionary) -> void:
    _gains.append({"text": "+ " + Items.item_name(item), "color": Items.RARITY[item["rarity"]]["color"], "time": 2.0})
    if _gains.size() > 4:
        _gains.pop_front()


func feed(killer: Node3D, victim: Node3D) -> void:
    _feed.append({"killer": killer.display_name if killer else "", "victim": victim.display_name, "icon": killer.item().get("id", "") if killer else "", "mine": killer == game.player or victim == game.player, "time": 5.0})
    if _feed.size() > 5:
        _feed.pop_front()


func show_hit(at: Vector3, amount: float, head: bool, dead: bool, shielded: bool) -> void:
    _hit_time = 0.35 if dead else 0.16
    _hit_color = Ui.RED if dead else (Ui.YELLOW if head else (BLUE if shielded else Color.WHITE))
    if not _numbers.is_empty() and _numbers[-1]["age"] < 0.12 and _numbers[-1]["at"].distance_to(at) < 1.5:
        _numbers[-1]["amount"] += amount
        _numbers[-1]["age"] = 0.0
        return
    _numbers.append({"at": at + Vector3(randf_range(-0.2, 0.2), 0.35, 0), "amount": amount, "color": _hit_color, "big": head or dead, "age": 0.0})


func hit_from(pos: Vector3) -> void:
    _hits.append({"pos": pos, "time": 1.0})
    if _hits.size() > 4:
        _hits.pop_front()


func _process(delta: float) -> void:
    hurt = maxf(0.0, hurt - delta * 2.5)
    _hit_time = maxf(0.0, _hit_time - delta)
    _toast_time = maxf(0.0, _toast_time - delta)
    _banner_time = maxf(0.0, _banner_time - delta)
    _place_time = maxf(0.0, _place_time - delta)
    _kill_time = maxf(0.0, _kill_time - delta)
    _health_shown = move_toward(_health_shown, game.player.health, delta * 60.0)
    if big_map and (game.finished or not game.player.alive):
        big_map = false
    for list: Array[Dictionary] in [_feed, _gains, _hits]:
        for i in range(list.size() - 1, -1, -1):
            list[i]["time"] -= delta
            if list[i]["time"] <= 0.0:
                list.remove_at(i)
    for i in range(_numbers.size() - 1, -1, -1):
        _numbers[i]["age"] += delta
        if _numbers[i]["age"] > 0.9:
            _numbers.remove_at(i)
    _action = game.action_for(game.player) if game.player.alive and game.player.state == "sol" and not game.finished else {}
    queue_redraw()


# ---------- Dessin ----------

func _text(pos: Vector2, text: String, font_size: int, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, width := 600.0, title := false) -> void:
    var font := Ui.title_font() if title else Ui.text_font()
    if align == HORIZONTAL_ALIGNMENT_CENTER:
        pos.x -= width / 2.0
    elif align == HORIZONTAL_ALIGNMENT_RIGHT:
        pos.x -= width
    draw_string_outline(font, pos, text, align, width, font_size, 6, Color(0.01, 0.03, 0.12, 0.75 * color.a))
    draw_string(font, pos, text, align, width, font_size, color)


func _slant(rect: Rect2, color: Color, lean := 8.0) -> void:
    if rect.size.x < 0.5:
        return
    draw_colored_polygon(PackedVector2Array([rect.position + Vector2(lean, 0), Vector2(rect.end.x + lean, rect.position.y), rect.end - Vector2(0, 0), Vector2(rect.position.x, rect.end.y)]), color)


func _bar(rect: Rect2, value: float, ghost: float, color: Color) -> void:
    _slant(rect.grow(3), Color(0.02, 0.05, 0.15, 0.72))
    _slant(Rect2(rect.position, Vector2(rect.size.x * ghost / 100.0, rect.size.y)), Color(1, 1, 1, 0.45))
    _slant(Rect2(rect.position, Vector2(rect.size.x * value / 100.0, rect.size.y)), color)
    _slant(Rect2(rect.position, Vector2(rect.size.x * value / 100.0, rect.size.y * 0.36)), Color(1, 1, 1, 0.2))
    for k in range(1, 4):
        var x := rect.position.x + rect.size.x * k / 4.0
        draw_line(Vector2(x + 8, rect.position.y), Vector2(x, rect.end.y), Color(0.02, 0.05, 0.15, 0.4), 2.0)


func _draw() -> void:
    var player: Node3D = game.player
    var center := size / 2.0
    if hurt > 0.0:
        for k in 6:
            draw_rect(Rect2(Vector2.ONE * k * 7, size - Vector2.ONE * k * 14), Color(1, 0.1, 0.2, hurt * 0.4 * (1.0 - k / 6.0)), false, 8.0)
    if player.alive and not game.finished:
        if player.scoped():
            _scope(center)
        if game.is_outside(player.global_position):
            draw_rect(Rect2(Vector2.ZERO, size), Color(0.45, 0.12, 1.0, 0.17))
            _text(Vector2(center.x, 185), "HORS DE LA ZONE !", 30, Color(1, 0.5, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 700, true)
        _markers(player)
        if player.state in ["sol", "grappin"]:
            _crosshair(center, player)
        else:
            _flight(center, player)
        _damage_arcs(center, player)
        _vitals(player)
        _forge(player)
        _slots(player)
        _progress(center, player)
        if touch:
            _touch_controls(player)
        else:
            _keys(player)
        if not _action.is_empty():
            var rect := action_rect()
            _slant(rect, Color(0.02, 0.06, 0.18, 0.85), 12)
            _slant(Rect2(rect.position, Vector2(7, rect.size.y)), _action.get("color", Ui.YELLOW), 12)
            _text(rect.get_center() + Vector2(8, 8), ("" if touch else "[E]  ") + _action["text"], 21, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 330)
    for n in _numbers:
        var camera: Camera3D = player.camera
        var at: Vector3 = n["at"]
        if camera.is_position_behind(at):
            continue
        var t: float = n["age"]
        var pop := 1.0 + maxf(0.0, 0.14 - t) * 4.0
        _text(camera.unproject_position(at) + Vector2(0, -t * 55.0), str(roundi(n["amount"])), int((34 if n["big"] else 25) * pop), Color(n["color"], minf(1.0, (0.9 - t) * 3.0)), HORIZONTAL_ALIGNMENT_CENTER, 200, true)
    if _end:
        return
    _minimap(player)
    _feed_list()
    for i in _gains.size():
        _text(Vector2(center.x + 190, center.y + 60 + i * 24), _gains[i]["text"], 18, Color(_gains[i]["color"], minf(1.0, _gains[i]["time"])))
    if _place_time > 0.0:
        _text(Vector2(center.x, 128), _place.to_upper(), 38, Color(1, 1, 1, minf(1.0, _place_time)), HORIZONTAL_ALIGNMENT_CENTER, 800, true)
    if _toast_time > 0.0:
        _text(Vector2(center.x, 78), _toast, 24, Color(CYAN, minf(1.0, _toast_time * 2.0)), HORIZONTAL_ALIGNMENT_CENTER, 800)
    if _banner_time > 0.0:
        var a := minf(1.0, _banner_time * 3.0)
        _slant(Rect2(center.x - 360, center.y - 165, 720, 92 if _banner[1] == "" else 124), Color(0.02, 0.06, 0.2, 0.62 * a), 26)
        _text(Vector2(center.x, center.y - 98), _banner[0], 58, Color(Ui.YELLOW, a), HORIZONTAL_ALIGNMENT_CENTER, 900, true)
        _text(Vector2(center.x, center.y - 60), _banner[1], 22, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, 900)
    if _kill_time > 0.0:
        var a := minf(1.0, _kill_time * 2.0)
        _text(Vector2(center.x, center.y + 118), "ÉLIMINATION", 20, Color(Ui.RED, a), HORIZONTAL_ALIGNMENT_CENTER, 500, true)
        _text(Vector2(center.x, center.y + 150), _kill, 30, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, 500, true)


func _crosshair(center: Vector2, player: Node3D) -> void:
    var held: Dictionary = player.item()
    if not player.scoped():
        if held.get("id", "") == "pompe":
            var r := 30.0 if not player.aiming else 20.0
            for k in 4:
                draw_arc(center, r, k * PI / 2 + 0.35, k * PI / 2 + PI / 2 - 0.35, 12, Color(0, 0, 0, 0.5), 5.0, true)
                draw_arc(center, r, k * PI / 2 + 0.35, k * PI / 2 + PI / 2 - 0.35, 12, Color.WHITE, 2.5, true)
        else:
            var gap := 5.0 if player.aiming else 9.0 + minf(9.0, Vector2(player.velocity.x, player.velocity.z).length())
            for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
                draw_line(center + dir * gap, center + dir * (gap + 10), Color(0, 0, 0, 0.5), 5.0)
                draw_line(center + dir * gap, center + dir * (gap + 10), Color.WHITE, 2.5)
        draw_circle(center, 2.0, Color.WHITE)
        # Crochets cyan : le grappin peut s'accrocher ici
        if player.hook_target != Vector3.INF:
            for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
                var c := center + s * 42.0
                draw_line(c, c - Vector2(s.x * 11, 0), CYAN, 3.0)
                draw_line(c, c - Vector2(0, s.y * 11), CYAN, 3.0)
    if _hit_time > 0.0:
        for dir: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
            draw_line(center + dir * 9, center + dir * 20, _hit_color, 4.0)


func _scope(center: Vector2) -> void:
    var r := size.y * 0.44
    var steps := 48
    var far := size.length()
    for k in steps:
        var a := Vector2.from_angle(TAU * k / steps)
        var b := Vector2.from_angle(TAU * (k + 1) / steps)
        draw_colored_polygon(PackedVector2Array([center + a * r, center + b * r, center + b * far, center + a * far]), Color(0.0, 0.01, 0.03, 0.97))
    draw_arc(center, r, 0, TAU, 80, Color(0.15, 0.2, 0.3), 9.0, true)
    draw_arc(center, r - 7, 0, TAU, 80, Color(CYAN, 0.55), 2.0, true)
    draw_line(center - Vector2(r, 0), center - Vector2(14, 0), Color(0, 0, 0, 0.8), 2.0)
    draw_line(center + Vector2(14, 0), center + Vector2(r, 0), Color(0, 0, 0, 0.8), 2.0)
    draw_line(center - Vector2(0, r), center - Vector2(0, 14), Color(0, 0, 0, 0.8), 2.0)
    draw_line(center + Vector2(0, 14), center + Vector2(0, r), Color(0, 0, 0, 0.8), 2.0)
    for k in range(1, 6):
        draw_line(center + Vector2(-8, k * 34), center + Vector2(8, k * 34), Color(0, 0, 0, 0.8), 2.0)
    draw_circle(center, 3.0, Ui.RED)


# Baleine, piqué et vol plané : altitude, consigne et traits de vitesse.
func _flight(center: Vector2, player: Node3D) -> void:
    var key := "SAUT" if touch else "ESPACE"
    var text := ""
    var tint := CYAN
    match player.state:
        "baleine":
            var left: float = (game.whale.LAST_CALL - game.whale.travelled) / game.whale.SPEED if game.whale else 0.0
            text = "En attente des autres joueurs…" if game.waiting else ("%s : sauter de la baleine   (%d s)" % [key, maxi(0, ceili(left))] if game.whale and game.whale.travelled > game.whale.FIRST_CALL else "La baleine arrive au-dessus de l'île…")
        "plane":
            text = "%s : piquer vers le sol" % key if player.altitude > player.OPENING + 6.0 else "Atterrissage…"
        "chute":
            tint = Ui.YELLOW
            text = "%s : planer en douceur" % key
            var rush := clampf(-player.velocity.y / 44.0, 0.0, 1.0)
            _wind += get_process_delta_time() * 9.0
            for k in 22:
                var a := k * 2.399 + floorf(_wind + k * 0.37) * 1.7
                var t := fposmod(_wind + k * 0.37, 1.0)
                var dir := Vector2.from_angle(a)
                var from := center + dir * size.y * (0.42 + t * 0.4)
                draw_line(from, from + dir * (40.0 + 90.0 * t) * rush, Color(1, 1, 1, 0.34 * rush * (1.0 - t)), 2.5, true)
    var line := size.y * (0.6 if touch else 0.7)
    _slant(Rect2(center.x - 250, line, 500, 42), Color(0.02, 0.06, 0.18, 0.72), 10)
    _text(Vector2(center.x, line + 28), text, 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 490)
    if player.state == "baleine":
        return
    # Altimètre : la ligne jaune marque l'ouverture automatique
    var bar := Rect2(center.x + 330, center.y - 130, 12, 260)
    draw_rect(bar.grow(3), Color(0.02, 0.05, 0.15, 0.7))
    var level := clampf(player.altitude / 160.0, 0.0, 1.0)
    draw_rect(Rect2(bar.position.x, bar.end.y - bar.size.y * level, bar.size.x, bar.size.y * level), Color(tint, 0.85))
    var open_y: float = bar.end.y - bar.size.y * player.OPENING / 160.0
    draw_line(Vector2(bar.position.x - 8, open_y), Vector2(bar.end.x + 8, open_y), Ui.YELLOW, 3.0)
    _text(Vector2(bar.end.x + 14, bar.end.y - bar.size.y * level + 7), "%d m" % player.altitude, 19, Color.WHITE)


# Réserve d'énergie de la forge céleste.
func _forge(player: Node3D) -> void:
    var x := size.x / 2.0 - 222 if touch else 34.0
    var y := size.y - 186.0 if touch else size.y - 34.0
    var gold := Color(1.0, 0.8, 0.3)
    for k in 5:
        var part := clampf((player.energy - k * Piece.COST) / Piece.COST, 0.0, 1.0)
        var rect := Rect2(x + k * 74.4, y, 70, 9)
        _slant(rect.grow(2), Color(0.02, 0.05, 0.15, 0.72), 4)
        if part > 0.0:
            _slant(Rect2(rect.position, Vector2(rect.size.x * part, rect.size.y)), gold if part >= 1.0 else Color(gold, 0.45), 4)
    _text(Vector2(x + 390, y + 10), "FORGE", 14, Color(1.0, 0.88, 0.55), HORIZONTAL_ALIGNMENT_LEFT, 90, true)


# Noms des équipiers et fanions.
func _markers(player: Node3D) -> void:
    for other in game.fighters:
        if other == player or not other.alive or other.team != player.team:
            continue
        var at: Vector3 = other.global_position + Vector3(0, 2.35, 0)
        if player.camera.is_position_behind(at):
            continue
        var p: Vector2 = player.camera.unproject_position(at)
        if not get_rect().grow(60).has_point(p):
            continue
        draw_colored_polygon(PackedVector2Array([p + Vector2(-9, -12), p + Vector2(9, -12), p]), BLUE)
        _text(p + Vector2(0, -20), other.display_name, 16, Color(0.7, 0.88, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 200)
        draw_rect(Rect2(p + Vector2(-26, 3), Vector2(52 * other.health / 100.0, 5)), Color(0.35, 0.95, 0.5))


func _damage_arcs(center: Vector2, player: Node3D) -> void:
    for hit in _hits:
        var offset: Vector3 = hit["pos"] - player.global_position
        var angle: float = player.yaw - atan2(-offset.x, -offset.z) - PI / 2.0
        draw_arc(center, 128, angle - 0.28, angle + 0.28, 14, Color(1, 0.2, 0.3, hit["time"] * 0.85), 9.0, true)


func _vitals(player: Node3D) -> void:
    var x := size.x / 2.0 - 222 if touch else 34.0
    var y := size.y - 168.0 if touch else size.y - 92.0
    var w := 372.0
    _bar(Rect2(x, y, w, 17), player.shield, player.shield, BLUE)
    var low: bool = player.health < 35.0
    _bar(Rect2(x, y + 25, w, 21), player.health, maxf(_health_shown, player.health), Color(0.28, 0.86, 0.42) if not low else Color(1.0, 0.3 + 0.15 * sin(Time.get_ticks_msec() * 0.01), 0.35))
    _text(Vector2(x + w + 18, y + 16), str(ceili(player.shield)), 19, Color(0.65, 0.85, 1.0), HORIZONTAL_ALIGNMENT_LEFT, 80, true)
    _text(Vector2(x + w + 18, y + 44), str(ceili(player.health)), 23, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 80, true)


func _slots(player: Node3D) -> void:
    for i in 5:
        var rect := slot_rect(i)
        var item: Dictionary = player.slots[i]
        var active: bool = i == player.slot
        if active:
            rect = rect.grow(5)
            rect.position.y -= 6
        var tint: Color = Items.RARITY[item["rarity"]]["color"] if not item.is_empty() else Color(0.4, 0.5, 0.65)
        draw_rect(rect, Color(0.02, 0.05, 0.16, 0.7))
        if not item.is_empty():
            for k in 4:
                draw_rect(Rect2(rect.position + Vector2(0, rect.size.y * k / 4.0), Vector2(rect.size.x, rect.size.y * (4 - k) / 4.0)), Color(tint, 0.14))
            var icon: Texture2D = _icons[item["id"]]
            draw_texture_rect(icon, Rect2(rect.position + Vector2(3, 3), rect.size - Vector2(6, 14)), false)
            draw_rect(Rect2(rect.position + Vector2(0, rect.size.y - 5), Vector2(rect.size.x, 5)), tint)
            var count: int = item["ammo"] if item["type"] == "arme" else item["count"]
            _text(rect.end - Vector2(7, 11), str(count), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 60)
        draw_rect(rect, Color.WHITE if active else Color(tint, 0.5), false, 3.0 if active else 1.5)
        if not touch:
            _text(rect.position + Vector2(6, 18), str(i + 1), 14, Color(1, 1, 1, 0.7))
    var held: Dictionary = player.item()
    if held["type"] == "arme":
        var at := Vector2(size.x - 24, size.y - 118) if not touch else Vector2(size.x / 2.0 + 214, size.y - 193)
        var text := "%d / %d" % [held["ammo"], Items.WEAPONS[held["id"]]["mag"]]
        _text(at, text, 27, Color.WHITE if held["ammo"] > 0 else Ui.RED, HORIZONTAL_ALIGNMENT_RIGHT, 300, true)
        if not touch:
            _text(at + Vector2(-110, 0), Items.item_name(held), 18, Items.RARITY[held["rarity"]]["color"], HORIZONTAL_ALIGNMENT_RIGHT, 300)


func _progress(center: Vector2, player: Node3D) -> void:
    var held: Dictionary = player.item()
    var t := -1.0
    var text := ""
    var color := CYAN
    if player.reload_time >= 0.0:
        t = player.reload_time / float(Items.WEAPONS[held["id"]]["reload"])
        text = "Recharge"
    elif player.use_time >= 0.0:
        t = player.use_time / float(Items.HEALS[held["id"]]["time"])
        text = Items.item_name(held)
        color = Items.HEALS[held["id"]]["color"]
    if t < 0.0:
        return
    draw_arc(center, 58, 0, TAU, 48, Color(0.02, 0.05, 0.16, 0.5), 9.0, true)
    draw_arc(center, 58, -PI / 2.0, -PI / 2.0 + TAU * clampf(t, 0.01, 1.0), 48, color, 7.0, true)
    _text(center + Vector2(0, 88), text, 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 300)


func _keys(player: Node3D) -> void:
    var list := [["A", "Grappin", "%d" % player.hooks if player.hooks > 0 else "%d s" % ceili(player.hook_wait), player.hooks > 0], ["SHIFT", "Dash", "" if player.dash_wait <= 0.0 else "%d s" % ceili(player.dash_wait), player.dash_wait <= 0.0], ["F", "Onde", "" if player.wave_wait <= 0.0 else "%d s" % ceili(player.wave_wait), player.wave_wait <= 0.0]]
    var x := 34.0
    for k in 3:
        list.append([["C", "V", "X"][k], ["Pont", "Rempart", "Pilier"][k], "", player.energy >= Piece.COST])
    for row: Array in list:
        var ready: bool = row[3]
        var text: String = "%s  %s %s" % [row[0], row[1], row[2]]
        var w := 26.0 + Ui.text_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
        _slant(Rect2(x, size.y - 134, w, 28), Color(0.05, 0.3, 0.5, 0.75) if ready else Color(0.05, 0.07, 0.14, 0.7), 7)
        _text(Vector2(x + 15, size.y - 114), text, 16, Color.WHITE if ready else Color(0.6, 0.65, 0.75))
        x += w + 10


func _touch_controls(player: Node3D) -> void:
    var origin := _stick_origin if _fingers.values().has("stick") else Vector2(155, size.y - 160)
    draw_circle(origin, 78, Color(0.05, 0.12, 0.3, 0.3))
    draw_arc(origin, 78, 0, TAU, 48, Color(1, 1, 1, 0.5), 2.5, true)
    draw_circle(origin + stick * 78.0, 31, Color(1, 1, 1, 0.65))
    var waits := {"dash": [player.dash_wait, player.DASH_COOLDOWN], "onde": [player.wave_wait, player.WAVE_COOLDOWN], "grappin": [player.hook_wait if player.hooks == 0 else 0.0, player.HOOK_COOLDOWN]}
    var tints := {"tir": Color(1.0, 0.36, 0.3), "grappin": Color(0.1, 0.7, 0.85), "viser": Color(0.9, 0.7, 0.2), "pont": Color(0.75, 0.55, 0.15), "rempart": Color(0.75, 0.55, 0.15), "pilier": Color(0.75, 0.55, 0.15)}
    var all := buttons()
    var ground: bool = player.state in ["sol", "grappin"]
    for id: String in all:
        # En l'air, seul le bouton utile reste affiché
        if not ground and id != "saut":
            continue
        var pos: Vector2 = all[id][0]
        var r: float = all[id][1]
        var wait: Array = waits.get(id, [0.0, 1.0])
        if id in FORGE and player.energy < Piece.COST:
            draw_circle(pos, r, Color(0.1, 0.1, 0.16, 0.4))
            draw_arc(pos, r, 0, TAU, 40, Color(1, 1, 1, 0.3), 2.5, true)
            _text(pos + Vector2(0, 5), all[id][2], 12, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_CENTER, 90)
            continue
        var tint: Color = tints.get(id, Color(0.16, 0.36, 0.68))
        var held: bool = _fingers.values().has(id) or id == "viser" and player.aiming
        draw_circle(pos, r, Color(tint, 0.3 if wait[0] > 0.0 else (0.85 if held else 0.55)))
        draw_arc(pos, r, 0, TAU, 40, Color(1, 1, 1, 0.3 if wait[0] > 0.0 else 0.85), 2.5, true)
        if wait[0] > 0.0:
            draw_arc(pos, r, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - wait[0] / wait[1]), 32, CYAN, 5.0, true)
        var label: String = str(ceili(wait[0])) if wait[0] > 0.0 else all[id][2]
        if id == "tir" and player.item()["type"] == "soin":
            label = "UTILISER"
        if id == "saut" and not ground:
            label = {"plane": "PIQUER", "chute": "PLANER", "baleine": "SAUTER"}.get(player.state, label)
        if id in FORGE:
            label = ""
            _forge_icon(id, pos)
        _text(pos + Vector2(0, 6), label, 16 if id != "tir" else 21, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 140)
        if id == "grappin":
            for k in player.HOOK_CHARGES:
                draw_circle(pos + Vector2(-7 + k * 14, 23), 4.5, Color.WHITE if k < player.hooks else Color(1, 1, 1, 0.25))


func _forge_icon(id: String, pos: Vector2) -> void:
    match id:
        "pont":
            draw_line(pos + Vector2(-17, 11), pos + Vector2(17, -9), Color.WHITE, 6.0, true)
            for k in 3:
                draw_line(pos + Vector2(-11 + k * 11, 8 - k * 6.5), pos + Vector2(-11 + k * 11, 17), Color(1, 1, 1, 0.7), 2.0, true)
        "rempart":
            for k in 3:
                draw_rect(Rect2(pos + Vector2(-17 + k * 12, -11 - (4 if k == 1 else 0)), Vector2(10, 24 + (4 if k == 1 else 0))), Color.WHITE)
        "pilier":
            draw_colored_polygon(PackedVector2Array([pos + Vector2(-9, 16), pos + Vector2(-9, -4), pos + Vector2(9, -4), pos + Vector2(9, 16)]), Color.WHITE)
            draw_colored_polygon(PackedVector2Array([pos + Vector2(-9, -9), pos + Vector2(9, -9), pos + Vector2(0, -19)]), Color.WHITE)


func _minimap(player: Node3D) -> void:
    var rect := mini_rect()
    var here := Vector2(player.focus.global_position.x, player.focus.global_position.z)
    var middle := here
    var span := MINI_SPAN
    if big_map:
        var side := size.y - 60.0
        rect = Rect2((size.x - side) / 2.0, 30, side, side)
        middle = Vector2.ZERO
        span = Island.MAP_SIZE
        draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.1, 0.6))
    else:
        middle = middle.clamp(Vector2.ONE * -(Island.MAP_SIZE - span) / 2.0, Vector2.ONE * (Island.MAP_SIZE - span) / 2.0)
    var ratio := rect.size.x / span
    # Du terrain vers l'écran, centré sur « middle »
    var center := rect.get_center() - middle * ratio
    draw_rect(rect.grow(4), Color(0.02, 0.05, 0.16, 0.85))
    var pixels := _map.get_size().x / Island.MAP_SIZE
    draw_texture_rect_region(_map, rect, Rect2((middle + Vector2.ONE * (Island.MAP_SIZE - span) / 2.0) * pixels, Vector2.ONE * span * pixels))
    if game.whale:
        var a: Vector2 = game.whale.at(0.0)
        var b: Vector2 = game.whale.at(game.whale.HALF * 2.0)
        for k in 40:
            var p: Vector2 = center + a.lerp(b, k / 40.0) * ratio
            if rect.has_point(p):
                draw_circle(p, 2.0 if not big_map else 3.5, Color(0.75, 0.95, 1.0, 0.8))
        var whale: Vector2 = center + game.whale.at(game.whale.travelled) * ratio
        if rect.grow(-6).has_point(whale):
            var ahead := Vector2.from_angle(game.whale.angle)
            draw_colored_polygon(PackedVector2Array([whale + ahead * 13, whale + ahead.orthogonal() * 6, whale - ahead * 13, whale - ahead.orthogonal() * 6]), Color(0.35, 0.3, 0.95))
            draw_circle(whale, 3.0, Color.WHITE)
    _ring(rect, center + game.zone_center * ratio, game.zone_radius * ratio, Color(0.7, 0.35, 1.0), 3.0)
    _ring(rect, center + game.next_center * ratio, game.next_radius * ratio, Color.WHITE, 1.5)
    if big_map:
        for key: String in Island.PLACES:
            _text(center + Island.PLACES[key][0] * ratio, key, 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 220, true)
    for other in game.fighters:
        if other.alive and other != player and other.team == player.team:
            draw_circle((center + Vector2(other.global_position.x, other.global_position.z) * ratio).clamp(rect.position + Vector2(6, 6), rect.end - Vector2(6, 6)), 4.0 if not big_map else 6.0, BLUE)
    var pos := (center + here * ratio).clamp(rect.position + Vector2(8, 8), rect.end - Vector2(8, 8))
    var dir := Vector2(-sin(player.yaw), -cos(player.yaw))
    var side := dir.orthogonal()
    draw_colored_polygon(PackedVector2Array([pos + dir * 12, pos - dir * 7 + side * 8, pos - dir * 3, pos - dir * 7 - side * 8]), Color(0, 0, 0, 0.6))
    draw_colored_polygon(PackedVector2Array([pos + dir * 10, pos - dir * 6 + side * 6, pos - dir * 3, pos - dir * 6 - side * 6]), Ui.YELLOW)
    if big_map:
        draw_rect(rect, Color(1, 1, 1, 0.65), false, 2.0)
        _text(Vector2(size.x / 2.0, size.y - 8), "Touche la carte pour la fermer" if touch else "M : fermer la carte", 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
        return
    draw_rect(rect, Color(1, 1, 1, 0.65), false, 2.0)
    var y := rect.end.y + 26
    var right := rect.end.x
    var time := "%d:%02d" % [int(game.zone_wait) / 60, int(game.zone_wait) % 60]
    _text(Vector2(rect.position.x, y), ("ZONE " if game.shrinking else "") + time, 18, Color(0.85, 0.6, 1.0) if game.shrinking else Color.WHITE)
    if game.royale:
        _text(Vector2(right, y), "%d en vie   %d élim." % [game.alive_count(), player.kills], 16, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 160)
    else:
        _text(Vector2(right, y), "%d élim." % player.kills, 17, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 160)
        var mid := size.x / 2.0
        for k in 2:
            var s := k * 2 - 1
            var tint := BLUE if k == 0 else Ui.RED
            _slant(Rect2(mid + (s * 74 - 62), 14, 118, 44), Color(tint, 0.85), 10 * -s)
            _text(Vector2(mid + s * 40, 47), str(game.score[_side(k)]), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 60, true)
            for i in game.alive_count(_side(k)):
                draw_circle(Vector2(mid + s * (66 + i * 13), 36), 4.5, Color.WHITE)


# Mon équipe est toujours à gauche, en bleu.
func _side(k: int) -> int:
    return game.player.team if k == 0 else 1 - game.player.team


# Cercle limité au cadre de la mini-carte.
func _ring(rect: Rect2, center: Vector2, radius: float, color: Color, width: float) -> void:
    if radius < 1.0:
        return
    var last := center + Vector2(radius, 0)
    for k in range(1, 61):
        var next := center + Vector2.from_angle(TAU * k / 60.0) * radius
        if rect.has_point(last) and rect.has_point(next):
            draw_line(last, next, color, width, true)
        last = next


func _feed_list() -> void:
    var font := Ui.text_font()
    for i in _feed.size():
        var row := _feed[i]
        var a := minf(1.0, row["time"])
        var y := 250.0 + i * 31.0
        var right := size.x - 24.0
        var victim: String = row["victim"]
        var killer: String = row["killer"]
        var wv := font.get_string_size(victim, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
        var wk := font.get_string_size(killer, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
        var icon: Texture2D = _icons.get(row["icon"])
        var full := wv + wk + 62.0 if killer != "" else wv + 90.0
        _slant(Rect2(right - full - 12, y - 18, full + 8, 26), Color(0.35, 0.3, 0.05, 0.7 * a) if row["mine"] else Color(0.02, 0.05, 0.16, 0.6 * a), 6)
        _text(Vector2(right - 6, y), victim, 16, Color(1, 0.6, 0.62, a), HORIZONTAL_ALIGNMENT_RIGHT)
        if killer != "":
            if icon:
                draw_texture_rect(icon, Rect2(right - wv - 54, y - 22, 44, 34), false, Color(1, 1, 1, a))
            _text(Vector2(right - wv - 58, y), killer, 16, Color(0.7, 0.92, 1.0, a), HORIZONTAL_ALIGNMENT_RIGHT)
        else:
            _text(Vector2(right - wv - 12, y), "Éliminé :", 15, Color(0.8, 0.85, 0.95, a), HORIZONTAL_ALIGNMENT_RIGHT)


# ---------- Fin de partie ----------

func show_end(won: bool, rank: int, coins: int, xp: int) -> void:
    if _end:
        return
    stick = Vector2.ZERO
    firing = false
    _fingers.clear()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    var tint := Ui.YELLOW if won else Ui.RED
    _end = Control.new()
    _end.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_end)
    var shade := ColorRect.new()
    shade.color = Color(0.01, 0.03, 0.12, 0.3 if won else 0.55)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _end.add_child(shade)
    var column := VBoxContainer.new()
    column.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
    column.offset_left = 70
    column.offset_right = 560
    column.alignment = BoxContainer.ALIGNMENT_CENTER
    column.add_theme_constant_override("separation", 14)
    _end.add_child(column)
    var title := Ui.label("VICTOIRE !" if won else ("ÉLIMINÉ" if game.royale else "DÉFAITE"), 84, tint, true)
    title.add_theme_color_override("font_outline_color", Ui.NAVY)
    title.add_theme_constant_override("outline_size", 14)
    column.add_child(title)
    var line := "Place %d sur %d" % [rank, game.team_total()] if game.royale else "Score final : %d – %d" % [game.score[_side(0)], game.score[_side(1)]]
    column.add_child(Ui.label(line, 28))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 14)
    column.add_child(row)
    for stat: Array in [["ÉLIMINATIONS", str(game.player.kills), Color.WHITE], ["PIÈCES", "+%d" % coins, Ui.YELLOW], ["XP", "+%d" % xp, CYAN]]:
        var card := PanelContainer.new()
        var style := Ui.box(Color(0.04, 0.1, 0.28, 0.88), 0.1, 8, Color(stat[2], 0.6), 2)
        style.set_content_margin_all(16)
        card.add_theme_stylebox_override("panel", style)
        card.custom_minimum_size = Vector2(148, 0)
        var cell := VBoxContainer.new()
        card.add_child(cell)
        for part: Label in [Ui.label(stat[1], 38, stat[2], true), Ui.label(stat[0], 14, Color(0.75, 0.85, 1.0))]:
            part.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            cell.add_child(part)
        row.add_child(card)
    if Net.current:
        _again = Ui.button("RETOUR AU SALON", 30, Ui.YELLOW, func() -> void: get_tree().change_scene_to_file("res://scenes/Main.tscn"), Ui.NAVY)
        var leave := Ui.button("QUITTER LE SALON", 22, Color(0.1, 0.26, 0.6), func() -> void:
            Net.close()
            get_tree().change_scene_to_file("res://scenes/Main.tscn"))
        leave.custom_minimum_size = Vector2(440, 58)
        _again.custom_minimum_size = Vector2(440, 78)
        column.add_child(_again)
        column.add_child(leave)
        if game.host and not game.finished:
            # Si l'hôte part, la partie s'arrête pour tout le monde
            _again.disabled = true
            _again.text = "PARTIE EN COURS…"
            leave.text = "QUITTER (ARRÊTE LA PARTIE)"
    else:
        var again := Ui.button("REJOUER", 34, Ui.YELLOW, func() -> void: get_tree().reload_current_scene(), Ui.NAVY)
        again.custom_minimum_size = Vector2(440, 78)
        column.add_child(again)
        var lobby := Ui.button("RETOUR AU LOBBY", 24, Color(0.1, 0.26, 0.6), func() -> void: get_tree().change_scene_to_file("res://scenes/Main.tscn"))
        lobby.custom_minimum_size = Vector2(440, 60)
        column.add_child(lobby)
    column.modulate.a = 0.0
    column.position.x -= 60
    var tween := create_tween().set_parallel()
    tween.tween_property(column, "modulate:a", 1.0, 0.35)
    tween.tween_property(column, "position:x", column.position.x + 60, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# La partie est vraiment terminée pour tout le monde.
func game_over() -> void:
    if _again and _again.disabled:
        _again.disabled = false
        _again.text = "RETOUR AU SALON"
