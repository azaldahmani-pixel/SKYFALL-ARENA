extends RefCounted
# Style commun de l'interface : couleurs, polices, boutons inclinés.

const CYAN := Color(0.5, 0.86, 0.98)
const YELLOW := Color(1.0, 0.78, 0.24)
const NAVY := Color(0.07, 0.075, 0.13)
const RED := Color(1.0, 0.38, 0.33)
const PAPER := Color(0.97, 0.95, 0.9)
const MUTED := Color(0.71, 0.73, 0.8)
const INK := Color(0.07, 0.075, 0.13, 0.86)
const TILE := Color(0.17, 0.185, 0.29)
const CORAL := Color(0.93, 0.36, 0.3)

static var _title: Font
static var _text: Font


static func title_font() -> Font:
    if _title == null:
        _title = load("res://assets/police/titre.ttf")
    return _title


static func text_font() -> Font:
    if _text == null:
        _text = load("res://assets/police/texte.ttf")
    return _text


static func icon(id: String) -> Texture2D:
    return load("res://assets/icones/%s.svg" % id)


# Forme maison : deux coins coupés en diagonale, les deux autres presque droits.
static func box(color: Color, cut := 12, border := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.corner_detail = 1
    style.corner_radius_top_left = cut
    style.corner_radius_bottom_right = cut
    style.corner_radius_top_right = 3
    style.corner_radius_bottom_left = 3
    style.border_color = border
    style.set_border_width_all(width)
    style.anti_aliasing = true
    return style


static func label(text: String, size: int, color := Color.WHITE, title := false) -> Label:
    var node := Label.new()
    node.text = text
    node.add_theme_font_override("font", title_font() if title else text_font())
    node.add_theme_font_size_override("font_size", size)
    node.add_theme_color_override("font_color", color)
    node.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return node


# Bouton épais, avec une tranche plus sombre en bas qui s'écrase au toucher.
static func button(text: String, size: int, color: Color, action: Callable, ink := Color.WHITE, cut := 12, picture := "") -> Button:
    var node := Button.new()
    node.text = text
    node.focus_mode = Control.FOCUS_NONE
    node.add_theme_font_override("font", title_font())
    node.add_theme_font_size_override("font_size", size)
    for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
        node.add_theme_color_override(state, ink if state != "font_disabled_color" else Color(ink, 0.5))
    if picture != "":
        node.icon = icon(picture)
        node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        node.add_theme_constant_override("icon_max_width", int(size * 1.15))
        node.add_theme_constant_override("h_separation", 10)
        for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_disabled_color"]:
            node.add_theme_color_override(state, ink if state != "icon_disabled_color" else Color(ink, 0.5))
    paint(node, color, cut)
    node.pressed.connect(action)
    node.button_down.connect(func() -> void:
        node.pivot_offset = node.size / 2.0
        node.create_tween().tween_property(node, "scale", Vector2.ONE * 0.97, 0.05))
    node.button_up.connect(func() -> void:
        node.create_tween().tween_property(node, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
    return node


static func paint(node: Button, color: Color, cut := 12) -> void:
    for state: String in ["normal", "hover", "pressed", "disabled"]:
        var tint: Color = {"normal": color, "hover": color.lightened(0.1), "pressed": color.darkened(0.1), "disabled": Color(color, color.a * 0.45)}[state]
        var style := box(tint, cut, Color(tint.darkened(0.34), tint.a))
        style.border_width_bottom = 1 if state == "pressed" else 4
        style.content_margin_left = 14
        style.content_margin_right = 14
        style.content_margin_top = 4 if state == "pressed" else 0
        style.content_margin_bottom = 2 if state == "pressed" else 5
        node.add_theme_stylebox_override(state, style)
