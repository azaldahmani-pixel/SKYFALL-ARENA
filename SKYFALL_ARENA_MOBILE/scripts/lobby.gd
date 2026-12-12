extends Node3D

var angle := 0.0
var character: Node3D

func _ready() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = Sky.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.65, 0.75, 1.0)
    env.ambient_light_energy = 0.8
    world.environment = env
    add_child(world)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-50, -30, 0)
    sun.light_energy = 1.3
    add_child(sun)

    var floor := MeshInstance3D.new()
    var floor_mesh := PlaneMesh.new()
    floor_mesh.size = Vector2(30, 30)
    floor.mesh = floor_mesh
    var floor_mat := StandardMaterial3D.new()
    floor_mat.albedo_color = Color(0.12, 0.22, 0.32)
    floor.material_override = floor_mat
    floor.position.y = -0.15
    add_child(floor)

    var platform := MeshInstance3D.new()
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = 3.2
    cylinder.bottom_radius = 3.2
    cylinder.height = 0.35
    platform.mesh = cylinder
    var platform_mat := StandardMaterial3D.new()
    platform_mat.albedo_color = Color(0.15, 0.55, 0.8)
    platform.material_override = platform_mat
    add_child(platform)

    character = Node3D.new()
    character.position.y = 0.35
    add_child(character)
    _make_character()

    var camera := Camera3D.new()
    camera.position = Vector3(0, 3.2, 8)
    camera.look_at(Vector3(0, 1.2, 0))
    camera.current = true
    add_child(camera)

    _make_ui()

func _make_character() -> void:
    var body := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.48
    capsule.height = 1.5
    body.mesh = capsule
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.12, 0.75, 0.95)
    mat.metallic = 0.15
    body.material_override = mat
    body.position.y = 1.0
    character.add_child(body)

    var head := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.42
    sphere.height = 0.84
    head.mesh = sphere
    var head_mat := StandardMaterial3D.new()
    head_mat.albedo_color = Color(0.95, 0.72, 0.52)
    head.material_override = head_mat
    head.position.y = 2.0
    character.add_child(head)

func _make_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(24, 24)
    panel.custom_minimum_size = Vector2(280, 0)
    layer.add_child(panel)
    var box := VBoxContainer.new()
    panel.add_child(box)

    var title := Label.new()
    title.text = "SKYFALL ARENA"
    title.add_theme_font_size_override("font_size", 28)
    box.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "LOBBY • Prototype de départ"
    box.add_child(subtitle)

    var dance := Button.new()
    dance.text = "DANSE"
    dance.pressed.connect(_dance)
    box.add_child(dance)

    var play := Button.new()
    play.text = "JOUER (bientôt)"
    play.disabled = true
    box.add_child(play)

func _dance() -> void:
    if character:
        var tween := create_tween()
        tween.tween_property(character, "rotation:y", TAU, 0.8)
        tween.tween_property(character, "rotation:y", 0.0, 0.8)
