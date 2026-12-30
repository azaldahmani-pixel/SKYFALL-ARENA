extends Control
# Interface en partie : vie, inventaire, mini-carte, viseur, commandes tactiles, écran de fin.

const Save := preload("res://scripts/save.gd")
const Ui := preload("res://scripts/ui.gd")
const Items := preload("res://scripts/items.gd")
const Island := preload("res://scripts/island.gd")
const Piece := preload("res://scripts/piece.gd")
const Reliques := preload("res://scripts/reliques.gd")
const Net := preload("res://scripts/reseau.gd")
const MINI_SPAN := 230.0      # mètres visibles sur la mini-carte
const FORGE := ["pont", "rempart", "pilier"]
const LOOK_SPEED := 0.0052
const CYAN := Ui.CYAN
const BLUE := Color(0.38, 0.68, 1.0)
const GOLD := Color(1.0, 0.76, 0.3)
const GREEN := Color(0.46, 0.83, 0.42)
# Planche unique des formes et icônes (outils/planche.gd) : tout part en un seul dessin
const GLYPHS := ["tir", "viser", "saut", "dash", "grappin", "onde", "recharge", "pont", "rempart", "pilier", "sprint", "main", "relique", "temps", "vivants", "elim", "piquer", "planer"]
const ROUND := 118.0          # rayon des disques dans la planche
const HOOPS := [78.0, 46.0, 33.0]   # rayon à l'écran où chaque anneau fait deux points d'épaisseur
const CUT_FIRST := Rect2(32, 800, 64, 64)
const CUT_LAST := Rect2(160, 800, 64, 64)
const PLAIN := Rect2(288, 800, 64, 64)
const GEM := Rect2(400, 768, 128, 128)

var game: Node3D
var touch := false
var stick := Vector2.ZERO
var firing := false
var sprint := false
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
var _sheet: Texture2D
var _margin := Vector2.ZERO   # encoches à gauche et à droite de l'écran
var _vignette: GradientTexture2D
var _breath := 0.0            # visibilité de la jauge d'endurance


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    touch = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
    if not touch:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    _sheet = load("res://assets/images/planche.png")
    var ramp := Gradient.new()
    ramp.set_color(0, Color(1, 1, 1, 0))
    ramp.set_color(1, Color(1, 1, 1, 1))
    ramp.set_offset(0, 0.55)
    _vignette = GradientTexture2D.new()
    _vignette.gradient = ramp
    _vignette.width = 128
    _vignette.height = 128
    _vignette.fill = GradientTexture2D.FILL_RADIAL
    _vignette.fill_from = Vector2(0.5, 0.5)
    _vignette.fill_to = Vector2(1.0, 1.0)
    get_viewport().size_changed.connect(_fit)
    _fit()
    for id: String in ["pistolet", "pompe", "assaut", "sniper", "kit", "mini", "gros"] + Reliques.ORDER:
        _icons[id] = load("res://assets/images/icone_%s.png" % id)
    _map = load("res://assets/images/carte.jpg")


# ---------- Tactile ----------

# Laisse libres les encoches et coins arrondis des téléphones.
func _fit() -> void:
    _margin = Vector2.ZERO
    if not OS.has_feature("mobile"):
        return
    var window := Vector2(DisplayServer.window_get_size())
    var safe := DisplayServer.get_display_safe_area()
    if window.x > 0.0 and safe.size.x > 0:
        var unit := get_viewport_rect().size.x / window.x
        _margin = Vector2(clampf(safe.position.x * unit, 0.0, 90.0), clampf((window.x - safe.end.x) * unit, 0.0, 90.0))


func buttons() -> Dictionary:
    var r := size.x - _margin.y
    var l := _margin.x
    var b := size.y
    return {
        "tir": [Vector2(r - 142, b - 162), 62.0],
        "viser": [Vector2(r - 122, b - 294), 40.0],
        "saut": [Vector2(r - 262, b - 76), 44.0],
        "grappin": [Vector2(r - 258, b - 198), 42.0],
        "dash": [Vector2(r - 226, b - 304), 36.0],
        "onde": [Vector2(r - 358, b - 142), 34.0],
        "recharge": [Vector2(r - 350, b - 232), 30.0],
        "relique": [Vector2(r - 118, b - 392), 42.0],
        "pont": [Vector2(l + 62, b - 330), 35.0],
        "rempart": [Vector2(l + 146, b - 330), 35.0],
        "pilier": [Vector2(l + 230, b - 330), 35.0],
    }


func slot_rect(i: int) -> Rect2:
    if touch:
        return Rect2(size.x / 2.0 - 199 + i * 80.0, size.y - 88.0, 76, 74)
    return Rect2(size.x - 434 + i * 82.0, size.y - 104.0, 78, 78)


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
            var pull: Vector2 = (event.position - _stick_origin) / 78.0
            stick = pull.limit_length(1.0)
            # Pousser au-delà du cercle, vers l'avant : sprint
            sprint = pull.y < -1.2 and absf(pull.x) < -pull.y
        else:
            game.player.look(event.relative * LOOK_SPEED)


func mini_rect() -> Rect2:
    return Rect2(size.x - _margin.y - 190, 18, 170, 170)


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
    var ground: bool = game.player.state in ["sol", "grappin", "ailes"]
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
        sprint = false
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
    _place_time = 4.2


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


var _redraw := 0.0


func _process(delta: float) -> void:
    hurt = maxf(0.0, hurt - delta * 2.5)
    _hit_time = maxf(0.0, _hit_time - delta)
    _breath = move_toward(_breath, 1.0 if game.player.stamina < game.player.STAMINA else 0.0, delta * 3.0)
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
    # Qualité fluide : l'interface est redessinée trente fois par seconde, c'est assez pour l'œil
    _redraw += delta
    if not game.light or _redraw > 0.03:
        _redraw = 0.0
        _action = game.action_for(game.player) if game.player.alive and game.player.state == "sol" and not game.finished else {}
        queue_redraw()


# ---------- Dessin ----------

func _text(pos: Vector2, text: String, font_size: int, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, width := 600.0, title := false) -> void:
    var font := Ui.title_font() if title else Ui.text_font()
    if align == HORIZONTAL_ALIGNMENT_CENTER:
        pos.x -= width / 2.0
    elif align == HORIZONTAL_ALIGNMENT_RIGHT:
        pos.x -= width
    draw_string_outline(font, pos, text, align, width, font_size, 5, Color(0.04, 0.04, 0.08, 0.62 * color.a))
    draw_string(font, pos, text, align, width, font_size, color)


# Forme maison : coins haut gauche et bas droit coupés.
func _shape(rect: Rect2, cut: float) -> PackedVector2Array:
    var a := rect.position
    var b := rect.end
    cut = minf(cut, minf(rect.size.x, rect.size.y) * 0.5)
    return PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y), b - Vector2(0, cut), b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut)])


static func glyph_region(k: int) -> Rect2:
    return Rect2(16 + (k % 6) * 160, 16 + (k / 6) * 160, 128, 128)


# 0 : disque plein, puis les anneaux.
static func round_region(k: int) -> Rect2:
    return Rect2(k * 256, 496, 256, 256)


func _box(rect: Rect2, color: Color) -> void:
    draw_texture_rect_region(_sheet, rect, PLAIN, color)


# Trait horizontal ou vertical.
func _dash(from: Vector2, to: Vector2, color: Color, width: float) -> void:
    var side := Vector2(0, width / 2.0) if absf(from.y - to.y) < 0.01 else Vector2(width / 2.0, 0)
    var a := from.min(to) - side
    _box(Rect2(a, from.max(to) + side - a), color)


func _disc(at: Vector2, r: float, color: Color) -> void:
    var half := Vector2.ONE * r * 128.0 / ROUND
    draw_texture_rect_region(_sheet, Rect2(at - half, half * 2.0), round_region(0), color)


# Losange, de la pointe au centre « r ».
func _gem(at: Vector2, r: float, color: Color) -> void:
    var half := Vector2.ONE * r * 64.0 / 60.0
    draw_texture_rect_region(_sheet, Rect2(at - half, half * 2.0), GEM, color)


# Cercle fin, deux points d'épaisseur.
func _hoop(at: Vector2, r: float, color: Color) -> void:
    var half := Vector2.ONE * r * 128.0 / ROUND
    draw_texture_rect_region(_sheet, Rect2(at - half, half * 2.0), round_region(1 if r > 60.0 else (2 if r > 39.0 else 3)), color)


func _plate(rect: Rect2, color: Color, cut := 10.0, edge := Color.TRANSPARENT, width := 2.0) -> void:
    if rect.size.x < 1.0 or color.a <= 0.0:
        return
    # Bords calés sur les points de l'écran, pour que les morceaux se rejoignent sans trait
    var a := rect.position.round()
    var b := rect.end.round()
    cut = roundf(minf(cut, minf(rect.size.x, rect.size.y) * 0.5))
    var corner := Vector2.ONE * cut
    draw_texture_rect_region(_sheet, Rect2(a, corner), CUT_FIRST, color)
    draw_texture_rect_region(_sheet, Rect2(b - corner, corner), CUT_LAST, color)
    _box(Rect2(a.x + cut, a.y, b.x - a.x - cut, cut), color)
    if b.y - a.y > cut * 2.0:
        _box(Rect2(a.x, a.y + cut, b.x - a.x, b.y - a.y - cut * 2.0), color)
    _box(Rect2(a.x, b.y - cut, b.x - a.x - cut, cut), color)
    if edge.a > 0.0:
        var points := _shape(rect, cut)
        points.append(points[0])
        points.append(points[1])
        draw_polyline(points, edge, width, true)


func _glyph(id: String, at: Vector2, side: float, color := Color.WHITE) -> void:
    draw_texture_rect_region(_sheet, Rect2(at - Vector2.ONE * side / 2.0, Vector2.ONE * side), glyph_region(GLYPHS.find(id)), color)


# Part de disque sombre qui se vide pendant une attente (t : part restante).
func _pie(at: Vector2, r: float, t: float, color: Color) -> void:
    if t <= 0.01:
        return
    var points := PackedVector2Array([at])
    var n := maxi(3, int(36 * t))
    for k in n + 1:
        points.append(at + Vector2.from_angle(-PI / 2.0 - TAU * t * (1.0 - k / float(n))) * r)
    draw_colored_polygon(points, color)


func _veil(color: Color) -> void:
    if color.a > 0.01:
        draw_texture_rect(_vignette, Rect2(Vector2.ZERO, size), false, color)


func _draw() -> void:
    var player: Node3D = game.player
    var center := size / 2.0
    if player.alive and not game.finished and not _end:
        if player.scoped():
            _scope(center)
        var outside: bool = game.is_outside(player.global_position)
        if outside:
            _veil(Color(0.55, 0.22, 1.0, 0.75))
            _plate(Rect2(center.x - 150, 158, 300, 38), Color(0.4, 0.16, 0.75, 0.9), 10)
            _text(Vector2(center.x, 185), "REJOINS LA ZONE", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 300, true)
        if player.veiled():
            _veil(Color(0.45, 0.2, 0.8, 0.5))
        if player.danger == "gel":
            _veil(Color(0.7, 0.9, 1.0, 0.7))
        _veil(Color(0.9, 0.08, 0.1, clampf(hurt * 0.5 + maxf(0.0, 0.3 - player.health / 100.0) * (1.2 + 0.5 * sin(Time.get_ticks_msec() * 0.006)), 0.0, 0.8)))
        _markers(player)
        if player.state in ["sol", "grappin", "ailes", "comete"]:
            _crosshair(center, player)
        else:
            _flight(center, player)
        _damage_arcs(center, player)
        _vitals(player)
        _slots(player)
        _progress(center, player)
        if touch:
            _touch_controls(player)
        else:
            _keys(player)
        _offer(player)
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
    if Save.data["images"]:
        _text(Vector2(size.x / 2.0, 24), "%d images/s   3D %dp" % [roundi(game.fluid.fps), game.fluid.height()], 15, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 300)
    if not big_map:
        _feed_list()
        _news(center)
    _minimap(player)


# Invitation à ramasser, ouvrir, échanger.
func _offer(_player: Node3D) -> void:
    if _action.is_empty():
        return
    var rect := action_rect()
    var tint: Color = _action.get("color", Ui.YELLOW)
    var text: String = _action["text"]
    var font := Ui.text_font()
    var w := minf(460.0, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 92.0)
    rect = Rect2(size.x / 2.0 - w / 2.0, rect.position.y, w, rect.size.y)
    _plate(rect, Ui.INK, 12)
    _plate(Rect2(rect.position, Vector2(50, rect.size.y)), tint, 12)
    if touch:
        _glyph("main", rect.position + Vector2(25, rect.size.y / 2.0), 28, Ui.NAVY)
    else:
        draw_string(Ui.title_font(), rect.position + Vector2(0, 35), "E", HORIZONTAL_ALIGNMENT_CENTER, 50, 25, Ui.NAVY)
    draw_string(font, rect.position + Vector2(66, 33), text, HORIZONTAL_ALIGNMENT_LEFT, w - 74, 20, Ui.PAPER)


# Annonces : lieu, message, bannière, élimination, butin ramassé.
func _news(center: Vector2) -> void:
    for i in _gains.size():
        var a := minf(1.0, _gains[i]["time"])
        var row := Rect2(center.x + 96, center.y + 40 + i * 30, 0, 26)
        var text: String = _gains[i]["text"]
        row.size.x = Ui.text_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 26
        _plate(row, Color(Ui.INK, 0.7 * a), 7)
        _box(Rect2(row.position + Vector2(0, 7), Vector2(3, 19)), Color(_gains[i]["color"], a))
        draw_string(Ui.text_font(), row.position + Vector2(13, 19), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Ui.PAPER, a))
    if _place_time > 0.0 and _banner_time <= 0.0:
        # Le nom du lieu se déplie, puis sa règle apparaît dessous
        var a := minf(1.0, _place_time)
        var open := 1.0 - pow(1.0 - clampf((4.2 - _place_time) * 2.4, 0.0, 1.0), 3.0)
        var y := 104.0
        _text(Vector2(center.x, y), _place.to_upper(), 40, Color(Ui.PAPER, a * open), HORIZONTAL_ALIGNMENT_CENTER, 900, true)
        var half := (Ui.title_font().get_string_size(_place.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x / 2.0 + 12.0) * open
        _box(Rect2(center.x - half, y + 12, half * 2.0, 4), Color(_rule_tint.lightened(0.15), a))
        if _rule != "":
            _text(Vector2(center.x, y + 40), _rule, 18, Color(Ui.PAPER, a * clampf((3.7 - _place_time) * 2.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, 900)
    if _toast_time > 0.0:
        var a := minf(1.0, _toast_time * 2.0)
        var w := Ui.text_font().get_string_size(_toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 48.0
        var y := 200.0 if _place_time > 0.0 or not game.royale else 60.0
        _plate(Rect2(center.x - w / 2.0, y, w, 36), Color(Ui.INK, 0.86 * a), 10)
        draw_string(Ui.text_font(), Vector2(center.x - w / 2.0, y + 25), _toast, HORIZONTAL_ALIGNMENT_CENTER, w, 19, Color(Ui.PAPER, a))
    if _banner_time > 0.0:
        var a := minf(1.0, _banner_time * 3.0)
        var y := center.y - 170
        if _banner[1] != "":
            _plate(Rect2(center.x - 330, y, 660, 118), Color(Ui.INK, 0.8 * a), 22)
            _box(Rect2(center.x - 330, y + 22, 6, 96), Color(Ui.YELLOW, a))
        _text(Vector2(center.x, y + 66), _banner[0], 54 if _banner[1] != "" else 84, Color(Ui.PAPER if _banner[1] != "" else Ui.YELLOW, a), HORIZONTAL_ALIGNMENT_CENTER, 900, true)
        _text(Vector2(center.x, y + 98), _banner[1], 20, Color(Ui.YELLOW, a), HORIZONTAL_ALIGNMENT_CENTER, 900)
    if _kill_time > 0.0:
        var a := minf(1.0, _kill_time * 2.0)
        var pop := 1.0 + maxf(0.0, _kill_time - 2.2) * 1.5
        var w := Ui.title_font().get_string_size(_kill, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
        var y := center.y + 128
        _glyph("elim", Vector2(center.x - w / 2.0 - 22, y - 9), 34 * pop, Color(Ui.RED, a))
        _text(Vector2(center.x + 4, y), _kill, 24, Color(Ui.PAPER, a), HORIZONTAL_ALIGNMENT_CENTER, 500, true)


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
                _dash(center + dir * gap, center + dir * (gap + 10), Color(0, 0, 0, 0.5), 5.0)
            for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
                _dash(center + dir * gap, center + dir * (gap + 10), Color.WHITE, 2.5)
        _disc(center, 2.0, Color.WHITE)
        # Crochets cyan : le grappin peut s'accrocher ici
        if player.hook_target != Vector3.INF:
            for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
                var c := center + s * 42.0
                _dash(c, c - Vector2(s.x * 11, 0), CYAN, 3.0)
                _dash(c, c - Vector2(0, s.y * 11), CYAN, 3.0)
    if _hit_time > 0.0:
        for dir: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
            draw_line(center + dir * 9, center + dir * 20, _hit_color, 4.0)


func _scope(center: Vector2) -> void:
    var r := size.y * 0.44
    var steps := 48
    var far := size.length()
    var points := PackedVector2Array()
    var index := PackedInt32Array()
    for k in steps:
        var a := Vector2.from_angle(TAU * k / steps)
        points.append(center + a * r)
        points.append(center + a * far)
        var next := (k + 1) % steps * 2
        index.append_array([k * 2, k * 2 + 1, next + 1, k * 2, next + 1, next])
    RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), index, points, PackedColorArray([Color(0.0, 0.01, 0.03, 0.97)]))
    draw_arc(center, r, 0, TAU, 80, Color(0.15, 0.2, 0.3), 9.0, true)
    draw_arc(center, r - 7, 0, TAU, 80, Color(CYAN, 0.55), 2.0, true)
    draw_line(center - Vector2(r, 0), center - Vector2(14, 0), Color(0, 0, 0, 0.8), 2.0)
    draw_line(center + Vector2(14, 0), center + Vector2(r, 0), Color(0, 0, 0, 0.8), 2.0)
    draw_line(center - Vector2(0, r), center - Vector2(0, 14), Color(0, 0, 0, 0.8), 2.0)
    draw_line(center + Vector2(0, 14), center + Vector2(0, r), Color(0, 0, 0, 0.8), 2.0)
    for k in range(1, 6):
        draw_line(center + Vector2(-8, k * 34), center + Vector2(8, k * 34), Color(0, 0, 0, 0.8), 2.0)
    _disc(center, 3.0, Ui.RED)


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
    var w := Ui.text_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 56.0
    _plate(Rect2(center.x - w / 2.0, line, w, 40), Ui.INK, 11)
    draw_string(Ui.text_font(), Vector2(center.x - w / 2.0, line + 27), text, HORIZONTAL_ALIGNMENT_CENTER, w, 19, Ui.PAPER)
    if player.state == "baleine":
        return
    # Altimètre : la ligne jaune marque l'ouverture automatique
    var bar := Rect2(center.x + 300, center.y - 130, 8, 260)
    _box(bar.grow(3), Ui.INK)
    var level := clampf(player.altitude / 160.0, 0.0, 1.0)
    _box(Rect2(bar.position.x, bar.end.y - bar.size.y * level, bar.size.x, bar.size.y * level), Color(tint, 0.85))
    var open_y: float = bar.end.y - bar.size.y * player.OPENING / 160.0
    draw_line(Vector2(bar.position.x - 8, open_y), Vector2(bar.end.x + 8, open_y), Ui.YELLOW, 3.0)
    _text(Vector2(bar.end.x + 14, bar.end.y - bar.size.y * level + 7), "%d m" % player.altitude, 19, Color.WHITE)


# Réserve d'énergie de la forge céleste.
# Réserve d'énergie de la forge céleste : cinq losanges.
func _forge(player: Node3D, at: Vector2, gap: float) -> void:
    for k in 5:
        var part := clampf((player.energy - k * Piece.COST) / Piece.COST, 0.0, 1.0)
        var c := at + Vector2((k - 2) * gap, 0)
        var r := 8.0
        _gem(c, r + 2, Ui.INK)
        if part >= 1.0:
            _gem(c, r, GOLD)
        elif part > 0.05:
            _gem(c, r * part, Color(GOLD, 0.5))


# Noms des équipiers et fanions.
func _markers(player: Node3D) -> void:
    for other in game.fighters:
        if other == player or not other.alive or other.team != player.team:
            continue
        var at: Vector3 = other.shown() + Vector3(0, 2.35, 0)
        if player.camera.is_position_behind(at):
            continue
        var p: Vector2 = player.camera.unproject_position(at)
        if not get_rect().grow(60).has_point(p):
            continue
        draw_colored_polygon(PackedVector2Array([p + Vector2(-9, -12), p + Vector2(9, -12), p]), BLUE)
        _text(p + Vector2(0, -20), other.display_name, 16, Color(0.7, 0.88, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 200)
        _box(Rect2(p + Vector2(-27, 2), Vector2(54, 6)), Ui.INK)
        _box(Rect2(p + Vector2(-26, 3), Vector2(52 * other.health / 100.0, 4)), GREEN)


func _damage_arcs(center: Vector2, player: Node3D) -> void:
    for hit in _hits:
        var offset: Vector3 = hit["pos"] - player.global_position
        var angle: float = player.yaw - atan2(-offset.x, -offset.z) - PI / 2.0
        draw_arc(center, 128, angle - 0.28, angle + 0.28, 14, Color(1, 0.2, 0.3, hit["time"] * 0.85), 9.0, true)


# Bouclier en quatre segments, vie, puis endurance quand elle sert.
func _vitals(player: Node3D) -> void:
    var w := 396.0 if touch else 330.0
    var x := size.x / 2.0 - 199 if touch else 28.0
    var y := size.y - 140.0 if touch else size.y - 72.0
    _plate(Rect2(x - 5, y - 5, w + 10, 47), Ui.INK, 10)
    for k in 4:
        var seg := Rect2(x + k * (w + 4.0) / 4.0, y, (w - 12.0) / 4.0, 9)
        _box(seg, Color(1, 1, 1, 0.09))
        var part := clampf((player.shield - k * 25.0) / 25.0, 0.0, 1.0)
        _box(Rect2(seg.position, Vector2(seg.size.x * part, 9)), BLUE)
        _box(Rect2(seg.position, Vector2(seg.size.x * part, 3)), Color(1, 1, 1, 0.22))
    var bar := Rect2(x, y + 13, w, 24)
    var low: bool = player.health < 35.0
    var tint := GREEN if not low else Ui.CORAL.lerp(Color(1, 0.62, 0.5), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008))
    _box(bar, Color(1, 1, 1, 0.09))
    _box(Rect2(bar.position, Vector2(w * maxf(_health_shown, player.health) / 100.0, 24)), Color(1.0, 0.85, 0.75, 0.75))
    _box(Rect2(bar.position, Vector2(w * player.health / 100.0, 24)), tint)
    _box(Rect2(bar.position, Vector2(w * player.health / 100.0, 8)), Color(1, 1, 1, 0.16))
    _text(bar.position + Vector2(9, 19), str(ceili(player.health)), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 80, true)
    if player.shield > 0.0:
        _text(bar.position + Vector2(w - 9, 19), "+%d" % ceili(player.shield), 17, Color(0.86, 0.94, 1.0), HORIZONTAL_ALIGNMENT_RIGHT, 80, true)
    if _breath > 0.0:
        # Jauge d'endurance : pleine = 10 secondes de course
        var part: float = player.stamina / player.STAMINA
        var tone := Ui.CORAL if player.spent else Ui.YELLOW
        var line := Rect2(x + 26, y - 19, w - 26, 6)
        _glyph("sprint", Vector2(x + 9, y - 16), 22, Color(tone, _breath))
        _box(line.grow(2), Color(Ui.INK, 0.8 * _breath))
        _box(Rect2(line.position, Vector2(line.size.x * part, 6)), Color(tone, _breath))


func _outline(rect: Rect2, color: Color, edges: PackedVector2Array, tints: PackedColorArray) -> void:
    var points := _shape(rect, 11)
    for k in points.size():
        edges.append(points[k])
        edges.append(points[(k + 1) % points.size()])
        tints.append(color)


func _slots(player: Node3D) -> void:
    # Tous les contours fins partent ensemble à la fin
    var edges := PackedVector2Array()
    var tints := PackedColorArray()
    for i in 5:
        var rect := slot_rect(i)
        var item: Dictionary = player.slots[i]
        var active: bool = i == player.slot
        if active:
            rect = rect.grow(3)
            rect.position.y -= 5
        if item.is_empty():
            _plate(rect, Color(Ui.INK, 0.5), 11)
            _outline(rect, Color(1, 1, 1, 0.14), edges, tints)
            continue
        var tint: Color = Items.RARITY[item["rarity"]]["color"]
        _plate(rect, Color(tint.darkened(0.62), 0.92), 11)
        # Reflet diagonal de la couleur de rareté
        var a := rect.position
        var b := rect.end
        draw_colored_polygon(PackedVector2Array([Vector2(a.x, b.y), Vector2(a.x, b.y - rect.size.y * 0.45), Vector2(b.x, a.y + rect.size.y * 0.2), Vector2(b.x, b.y - 11), Vector2(b.x - 11, b.y)]), Color(tint, 0.3))
        draw_texture_rect(_icons[item["id"]], Rect2(a + Vector2(3, 0), rect.size - Vector2(6, 8)), false)
        if active:
            var points := _shape(rect, 11)
            points.append(points[0])
            points.append(points[1])
            draw_polyline(points, Ui.PAPER, 3.0, true)
        else:
            _outline(rect, Color(tint, 0.8), edges, tints)
        var count: int = item["ammo"] if item["type"] == "arme" else item["count"]
        _text(b - Vector2(8, 7), str(count) if item["type"] == "arme" else "×%d" % count, 17, Color.WHITE if count > 0 else Ui.RED, HORIZONTAL_ALIGNMENT_RIGHT, 60, true)
    if not edges.is_empty():
        draw_multiline_colors(edges, tints, 1.5, true)
    if not touch:
        for i in 5:
            _text(slot_rect(i).position + Vector2(39, 95), str(i + 1), 13, Color(Ui.PAPER, 0.95 if i == player.slot else 0.55), HORIZONTAL_ALIGNMENT_CENTER, 40)
    var held: Dictionary = player.item()
    if held["type"] == "arme":
        var right := slot_rect(4).end.x
        var y := size.y - 153.0 if touch else size.y - 126.0
        if touch and _breath > 0.0:
            y -= 14.0
        _text(Vector2(right, y), "%d" % Items.WEAPONS[held["id"]]["mag"], 17, Color(Ui.PAPER, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, 80, true)
        _text(Vector2(right - 30, y), "%d" % held["ammo"], 29, Ui.PAPER if held["ammo"] > 0 else Ui.RED, HORIZONTAL_ALIGNMENT_RIGHT, 80, true)
        _text(Vector2(right - 84, y - 1), Items.item_name(held), 17, Items.RARITY[held["rarity"]]["color"].lightened(0.2), HORIZONTAL_ALIGNMENT_RIGHT, 300)


func _progress(center: Vector2, player: Node3D) -> void:
    var held: Dictionary = player.item()
    var t := -1.0
    var text := ""
    var color := Ui.PAPER
    if player.reload_time >= 0.0:
        t = player.reload_time / float(Items.WEAPONS[held["id"]]["reload"])
        text = "Recharge"
    elif player.use_time >= 0.0:
        t = player.use_time / float(Items.HEALS[held["id"]]["time"])
        text = Items.item_name(held)
        color = Items.HEALS[held["id"]]["color"]
    if t < 0.0:
        return
    draw_arc(center, 46, 0, TAU, 48, Color(Ui.INK, 0.6), 8.0, true)
    draw_arc(center, 46, -PI / 2.0, -PI / 2.0 + TAU * clampf(t, 0.01, 1.0), 48, color, 5.0, true)
    _text(center + Vector2(0, 74), text, 16, Ui.PAPER, HORIZONTAL_ALIGNMENT_CENTER, 300)


# Clavier : une tuile par capacité, avec sa touche dessous.
func _keys(player: Node3D) -> void:
    var y := size.y - 162.0
    var x := 28.0
    _relic_badge(player, Vector2(x + 32, y + 22), 32.0, "T")
    x += 80.0
    for row: Array in [["grappin", "A", player.hook_wait if player.hooks == 0 else 0.0, player.HOOK_COOLDOWN], ["dash", "G", player.dash_wait, player.DASH_COOLDOWN], ["onde", "F", player.wave_wait, player.WAVE_COOLDOWN]]:
        _tile(Rect2(x, y, 44, 44), row[0], row[1], row[2], row[3], true)
        if row[0] == "grappin":
            for k in player.HOOK_CHARGES:
                _disc(Vector2(x + 34 - k * 9, y + 37), 3.0, Ui.YELLOW if k < player.hooks else Color(1, 1, 1, 0.25))
        x += 50.0
    x += 12.0
    _forge(player, Vector2(x + 72, y - 15), 24.0)
    for k in 3:
        _tile(Rect2(x, y, 44, 44), FORGE[k], ["C", "V", "X"][k], 0.0, 1.0, player.energy >= Piece.COST, GOLD)
        x += 50.0


func _tile(rect: Rect2, id: String, key: String, wait: float, total: float, ready: bool, tint := Color.WHITE) -> void:
    var on := ready and wait <= 0.0
    _plate(rect, Color(Ui.TILE, 0.92) if on else Color(Ui.INK, 0.7), 9)
    _glyph(id, rect.get_center(), 28, tint if on else Color(1, 1, 1, 0.3))
    if wait > 0.0:
        _box(Rect2(rect.position + Vector2(0, rect.size.y - 4), Vector2(rect.size.x * (1.0 - wait / total) - 4, 4)), Ui.YELLOW)
        _text(rect.get_center() + Vector2(0, 7), str(ceili(wait)), 19, Ui.PAPER, HORIZONTAL_ALIGNMENT_CENTER, 44, true)
    _text(Vector2(rect.get_center().x, rect.end.y + 17), key, 13, Color(Ui.PAPER, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 44)


# Médaillon de la relique portée.
func _relic_badge(player: Node3D, at: Vector2, r: float, key: String) -> void:
    var empty: bool = player.relic.is_empty()
    var tint: Color = Color(1, 1, 1, 0.3) if empty else Reliques.LIST[player.relic["id"]]["color"]
    var points := PackedVector2Array()
    for k in 9:
        points.append(at + Vector2.from_angle(PI / 8.0 + k * PI / 4.0) * r)
    draw_colored_polygon(points.slice(0, 8), Color(Ui.INK, 0.6) if empty else Color(tint.darkened(0.6), 0.94))
    if empty:
        _glyph("relique", at, r * 0.95, Color(1, 1, 1, 0.28))
        draw_polyline(points, Color(1, 1, 1, 0.2), 1.5, true)
    else:
        var info: Dictionary = Reliques.LIST[player.relic["id"]]
        var active: bool = player.relic_time > 0.0
        var waiting: bool = player.relic_wait > 0.0 and not active
        draw_texture_rect(_icons[player.relic["id"]], Rect2(at - Vector2.ONE * r * 0.86, Vector2.ONE * r * 1.72), false, Color(1, 1, 1, 0.35 if waiting else 1.0))
        draw_polyline(points, Color(tint, 0.4) if waiting else tint, 3.0, true)
        if active:
            draw_arc(at, r + 6, -PI / 2.0, -PI / 2.0 + TAU * player.relic_time / float(info["time"]), 40, Color.WHITE, 4.0, true)
        elif waiting:
            draw_arc(at, r + 6, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - player.relic_wait / (float(info["wait"]) + float(info["time"]))), 40, tint, 3.0, true)
            _text(at + Vector2(0, 8), str(ceili(player.relic_wait)), 23, Ui.PAPER, HORIZONTAL_ALIGNMENT_CENTER, 60, true)
        else:
            _hoop(at, r + 6 + 2.0 * sin(Time.get_ticks_msec() * 0.004), Color(tint, 0.45))
    if key != "":
        _text(at + Vector2(0, r + 21), key, 13, Color(Ui.PAPER, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 44)


func _touch_controls(player: Node3D) -> void:
    var ground: bool = player.state in ["sol", "grappin", "ailes"]
    var held_stick: bool = _fingers.values().has("stick")
    var origin := _stick_origin if held_stick else Vector2(_margin.x + 158, size.y - 156)
    _disc(origin, 78, Color(Ui.INK, 0.3))
    _hoop(origin, 78, Color(1, 1, 1, 0.3))
    _disc(origin + stick * 78.0, 30, Color(Ui.PAPER, 0.85 if held_stick else 0.55))
    if ground:
        # Repère de sprint au-dessus du cercle
        var tone := Ui.CORAL if player.spent else (Ui.YELLOW if player.sprinting else Color(1, 1, 1, 0.5))
        var top := origin + Vector2(0, -104)
        if held_stick:
            _disc(top, 21, Color(Ui.INK, 0.6))
            draw_arc(top, 21, -PI / 2.0, -PI / 2.0 + TAU * player.stamina / player.STAMINA, 32, tone, 3.0, true)
            _glyph("sprint", top, 26, tone)
    var waits := {"dash": [player.dash_wait, player.DASH_COOLDOWN], "onde": [player.wave_wait, player.WAVE_COOLDOWN], "grappin": [player.hook_wait if player.hooks == 0 else 0.0, player.HOOK_COOLDOWN]}
    var all := buttons()
    if ground:
        _forge(player, Vector2(_margin.x + 146, size.y - 384), 26.0)
    for id: String in all:
        # En l'air, seul le bouton utile reste affiché
        if not ground and id != "saut":
            continue
        var pos: Vector2 = all[id][0]
        var r: float = all[id][1]
        if id == "relique":
            _relic_badge(player, pos, r, "")
            continue
        var wait: Array = waits.get(id, [0.0, 1.0])
        var idle: bool = wait[0] > 0.0 or id in FORGE and player.energy < Piece.COST
        var pressed: bool = _fingers.values().has(id) or id == "viser" and player.aiming
        var fill := Color(Ui.CORAL, 0.86) if id == "tir" else Color(Ui.INK, 0.62)
        if pressed:
            fill = Color(Ui.PAPER, 0.9)
            r *= 0.95
        _disc(pos, r, Color(fill, fill.a * (0.6 if idle else 1.0)))
        _hoop(pos, r, Color(1, 1, 1, 0.16 if idle else 0.4))
        var ink := Ui.NAVY if pressed else (GOLD if id in FORGE else Ui.PAPER)
        var picture := id
        if id == "saut" and not ground:
            picture = {"plane": "piquer", "chute": "planer"}.get(player.state, "piquer")
        if id == "tir" and player.item()["type"] == "soin":
            draw_texture_rect(_icons[player.item()["id"]], Rect2(pos - Vector2(38, 38), Vector2(76, 76)), false)
        else:
            _glyph(picture, pos, r * (0.98 if id != "tir" else 0.86), Color(ink, 0.35 if idle else 1.0))
        if wait[0] > 0.0:
            draw_arc(pos, r - 2, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - wait[0] / wait[1]), 40, Ui.YELLOW, 4.0, true)
            _text(pos + Vector2(0, 8), str(ceili(wait[0])), 22, Ui.PAPER, HORIZONTAL_ALIGNMENT_CENTER, 60, true)
        if id == "grappin":
            for k in player.HOOK_CHARGES:
                _disc(pos + Vector2(-7 + k * 14, r + 9), 4.0, Ui.YELLOW if k < player.hooks else Color(1, 1, 1, 0.3))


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
        _box(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.1, 0.72))
    else:
        middle = middle.clamp(Vector2.ONE * -(Island.MAP_SIZE - span) / 2.0, Vector2.ONE * (Island.MAP_SIZE - span) / 2.0)
    var ratio := rect.size.x / span
    # Du terrain vers l'écran, centré sur « middle »
    var center := rect.get_center() - middle * ratio
    _box(rect.grow(4), Ui.INK)
    var pixels := _map.get_size().x / Island.MAP_SIZE
    draw_texture_rect_region(_map, rect, Rect2((middle + Vector2.ONE * (Island.MAP_SIZE - span) / 2.0) * pixels, Vector2.ONE * span * pixels))
    if game.whale:
        var a: Vector2 = game.whale.at(0.0)
        var b: Vector2 = game.whale.at(game.whale.HALF * 2.0)
        for k in 40:
            var p: Vector2 = center + a.lerp(b, k / 40.0) * ratio
            if rect.has_point(p):
                _disc(p, 2.0 if not big_map else 3.5, Color(0.75, 0.95, 1.0, 0.8))
        var whale: Vector2 = center + game.whale.at(game.whale.travelled) * ratio
        if rect.grow(-6).has_point(whale):
            var ahead := Vector2.from_angle(game.whale.angle)
            draw_colored_polygon(PackedVector2Array([whale + ahead * 13, whale + ahead.orthogonal() * 6, whale - ahead * 13, whale - ahead.orthogonal() * 6]), Color(0.35, 0.3, 0.95))
            _disc(whale, 3.0, Color.WHITE)
    _ring(rect, center + game.zone_center * ratio, game.zone_radius * ratio, Color(0.7, 0.35, 1.0), 3.0)
    _ring(rect, center + game.next_center * ratio, game.next_radius * ratio, Color.WHITE, 1.5)
    if big_map:
        for key: String in Island.PLACES:
            _text(center + Island.PLACES[key][0] * ratio + Vector2(0, 5), key, 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 220, true)
    for other in game.fighters:
        if other.alive and other != player and other.team == player.team:
            _disc((center + Vector2(other.global_position.x, other.global_position.z) * ratio).clamp(rect.position + Vector2(6, 6), rect.end - Vector2(6, 6)), 4.0 if not big_map else 6.0, BLUE)
    var pos := (center + here * ratio).clamp(rect.position + Vector2(8, 8), rect.end - Vector2(8, 8))
    var dir := Vector2(-sin(player.yaw), -cos(player.yaw))
    var side := dir.orthogonal()
    draw_colored_polygon(PackedVector2Array([pos + dir * 12, pos - dir * 7 + side * 8, pos - dir * 3, pos - dir * 7 - side * 8]), Color(0, 0, 0, 0.6))
    draw_colored_polygon(PackedVector2Array([pos + dir * 10, pos - dir * 6 + side * 6, pos - dir * 3, pos - dir * 6 - side * 6]), Ui.YELLOW)
    if big_map:
        _text(Vector2(size.x / 2.0, size.y - 8), "Touche la carte pour la fermer" if touch else "M : fermer la carte", 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
        return
    # Bandeau sous la mini-carte : zone, survivants, éliminations
    var strip := Rect2(rect.position + Vector2(-4, rect.size.y + 4), Vector2(rect.size.x + 8, 30))
    _box(strip, Color(0.4, 0.18, 0.72, 0.92) if game.shrinking else Ui.INK)
    var y := strip.position.y + 22.0
    var font := Ui.title_font()
    _glyph("temps", Vector2(strip.position.x + 16, y - 7), 19, Ui.PAPER)
    draw_string(font, Vector2(strip.position.x + 30, y), "%d:%02d" % [int(game.zone_wait) / 60, int(game.zone_wait) % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Ui.PAPER)
    _glyph("elim", Vector2(strip.end.x - 42, y - 7), 19, Ui.PAPER)
    draw_string(font, Vector2(strip.end.x - 29, y), str(player.kills), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Ui.PAPER)
    if game.royale:
        _glyph("vivants", Vector2(strip.get_center().x, y - 7), 19, Ui.PAPER)
        draw_string(font, Vector2(strip.get_center().x + 13, y), str(game.alive_count()), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Ui.PAPER)
        return
    # Score des équipes : la mienne à gauche
    var mid := size.x / 2.0
    for k in 2:
        var way := k * 2 - 1
        var tint := BLUE if k == 0 else Ui.CORAL
        var plate := Rect2(mid - 60 if k == 0 else mid + 4, 12, 56, 48)
        _plate(plate, tint, 10)
        draw_string(font, plate.position + Vector2(0, 37), str(game.score[_side(k)]), HORIZONTAL_ALIGNMENT_CENTER, 56, 34, Color.WHITE)
        for i in game.alive_count(_side(k)):
            _glyph("vivants", Vector2(mid + way * (78 + i * 20), 36), 18, tint.lightened(0.25))


# Mon équipe est toujours à gauche, en bleu.
func _side(k: int) -> int:
    return game.player.team if k == 0 else 1 - game.player.team


# Cercle limité au cadre de la mini-carte.
func _ring(rect: Rect2, center: Vector2, radius: float, color: Color, width: float) -> void:
    if radius < 1.0:
        return
    var last := center + Vector2(radius, 0)
    var points := PackedVector2Array()
    for k in range(1, 61):
        var next := center + Vector2.from_angle(TAU * k / 60.0) * radius
        if rect.has_point(last) and rect.has_point(next):
            points.append(last)
            points.append(next)
        last = next
    if not points.is_empty():
        draw_multiline(points, color, width, true)


func _feed_list() -> void:
    var font := Ui.text_font()
    for i in _feed.size():
        var row := _feed[i]
        var a := minf(1.0, row["time"])
        var victim: String = row["victim"]
        var killer: String = row["killer"]
        var wv := font.get_string_size(victim, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
        var wk := font.get_string_size(killer, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
        var full := wv + wk + 74.0
        # À droite sous la carte sur PC, en haut à gauche au tactile, loin des pouces
        var x := _margin.x + 20.0 if touch else size.x - 20.0 - full
        var y := (24.0 if touch else 246.0) + i * 31.0
        _plate(Rect2(x, y, full, 27), Color(0.42, 0.3, 0.08, 0.82 * a) if row["mine"] else Color(Ui.INK, 0.72 * a), 7)
        var icon: Texture2D = _icons.get(row["icon"])
        if killer != "":
            draw_string(font, Vector2(x + 12, y + 19), killer, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.8, 0.92, 1.0, a))
        if icon:
            draw_texture_rect(icon, Rect2(x + wk + 18, y - 6, 40, 40), false, Color(1, 1, 1, a))
        else:
            _glyph("elim", Vector2(x + wk + 38, y + 13), 20, Color(Ui.RED, a))
        draw_string(font, Vector2(x + wk + 62, y + 19), victim, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.72, 0.68, a))


# ---------- Fin de partie ----------

func show_end(won: bool, rank: int, coins: int, xp: int) -> void:
    if _end:
        return
    stick = Vector2.ZERO
    sprint = false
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
        var style := Ui.box(Ui.INK, 12)
        style.set_content_margin_all(16)
        card.add_theme_stylebox_override("panel", style)
        card.custom_minimum_size = Vector2(148, 0)
        var cell := VBoxContainer.new()
        card.add_child(cell)
        for part: Label in [Ui.label(stat[1], 38, stat[2], true), Ui.label(stat[0], 14, Ui.MUTED)]:
            part.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            cell.add_child(part)
        row.add_child(card)
    if Net.current:
        _again = Ui.button("RETOUR AU SALON", 30, Ui.YELLOW, func() -> void: get_tree().change_scene_to_file("res://scenes/Main.tscn"), Ui.NAVY)
        var leave := Ui.button("QUITTER LE SALON", 22, Ui.TILE, func() -> void:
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
        var lobby := Ui.button("RETOUR AU LOBBY", 24, Ui.TILE, func() -> void: get_tree().change_scene_to_file("res://scenes/Main.tscn"))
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
