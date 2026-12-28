extends Node3D
# Lobby : personnage 3D, danse et lancement de la partie.

const Model := preload("res://scripts/model.gd")
const Game := preload("res://scripts/game.gd")

var character: Model
var dancing := false


func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    Game.make_world(self)
    _disc(3.2, 0.4, -0.2, Model.material(Color(0.14, 0.22, 0.38)))
    _disc(3.35, 0.1, -0.1, Model.material(Color(0.15, 0.85, 1.0), 1.5))
    _disc(1.6, 0.06, 0.02, Model.material(Color(0.55, 0.3, 1.0), 1.0))

    var pivot := Node3D.new()
    pivot.rotation.y = PI + 0.35
    add_child(pivot)
    character = Model.new()
    pivot.add_child(character)
    character.build(Color(0.1, 0.75, 1.0))

    var camera := Camera3D.new()
    camera.fov = 45.0
    add_child(camera)
    camera.look_at_from_position(Vector3(-1.6, 1.9, 6.2), Vector3(-1.2, 1.15, 0))
    camera.make_current()
    _make_ui()


func _process(delta: float) -> void:
    character.animate(delta, 0.0, true, false, dancing)


func _disc(radius: float, height: float, y: float, mat: Material) -> void:
    var node := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    node.mesh = mesh
    node.material_override = mat
    node.position.y = y
    add_child(node)


func _make_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
    for side: String in ["left", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 56)
    layer.add_child(margin)
    var box := VBoxContainer.new()
    box.alignment = BoxContainer.ALIGNMENT_CENTER
    box.add_theme_constant_override("separation", 16)
    margin.add_child(box)
    _label(box, "SKYFALL ARENA", 56, Color.WHITE)
    _label(box, "15 combattants. Une île. Un seul survivant.", 20, Color(0.85, 0.95, 1.0))
    _button(box, "JOUER", 34, func() -> void: get_tree().change_scene_to_file("res://scenes/Game.tscn"))
    _button(box, "DANSE", 22, func() -> void: dancing = not dancing)
    if not OS.has_feature("mobile"):
        _label(box, "ZQSD : bouger    Souris : viser    Clic : tirer\nEspace : sauter    Shift : dash    E : onde de choc\nÉchap : libérer la souris", 17, Color(0.85, 0.95, 1.0))


func _label(box: Control, text: String, font_size: int, color: Color) -> void:
    var label := Label.new()
    label.text = text
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.25))
    label.add_theme_constant_override("outline_size", 8)
    box.add_child(label)


func _button(box: Control, text: String, font_size: int, action: Callable) -> void:
    var button := Button.new()
    button.text = text
    button.custom_minimum_size = Vector2(340, 74)
    button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    button.add_theme_font_size_override("font_size", font_size)
    button.pressed.connect(action)
    box.add_child(button)
