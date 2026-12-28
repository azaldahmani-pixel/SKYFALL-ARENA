extends RefCounted
# Style commun de l'interface : couleurs, polices, boutons inclinés.

const CYAN := Color(0.3, 0.9, 1.0)
const YELLOW := Color(1.0, 0.86, 0.16)
const NAVY := Color(0.03, 0.07, 0.2)
const RED := Color(1.0, 0.32, 0.42)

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


static func box(color: Color, skew := 0.0, radius := 8, border := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.skew = Vector2(skew, 0)
    style.set_corner_radius_all(radius)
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


static func button(text: String, size: int, color: Color, action: Callable, ink := Color.WHITE, skew := 0.15, border := Color.TRANSPARENT) -> Button:
    var node := Button.new()
    node.text = text
    node.focus_mode = Control.FOCUS_NONE
    node.add_theme_font_override("font", title_font())
    node.add_theme_font_size_override("font_size", size)
    for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
        node.add_theme_color_override(state, ink if state != "font_disabled_color" else Color(ink, 0.6))
    var width := 2 if border.a > 0.0 else 0
    node.add_theme_stylebox_override("normal", box(color, skew, 7, border, width))
    node.add_theme_stylebox_override("hover", box(color.lightened(0.14), skew, 7, border if width else Color.WHITE, maxi(width, 2)))
    node.add_theme_stylebox_override("pressed", box(color.darkened(0.15), skew, 7, Color.WHITE, 2))
    node.add_theme_stylebox_override("disabled", box(Color(color, 0.4), skew, 7))
    node.pressed.connect(action)
    # Petit rebond au toucher
    node.button_down.connect(func() -> void:
        node.pivot_offset = node.size / 2.0
        node.create_tween().tween_property(node, "scale", Vector2.ONE * 0.95, 0.06))
    node.button_up.connect(func() -> void:
        node.create_tween().tween_property(node, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
    return node
