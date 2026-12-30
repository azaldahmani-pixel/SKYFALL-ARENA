extends Node
# Chargé au démarrage. Sur ordinateur : plein écran, F11 (Ctrl + Cmd + F sur Mac) pour en sortir ou y revenir.

const Save := preload("res://scripts/save.gd")


static func shortcut() -> String:
    return "Ctrl + Cmd + F" if OS.has_feature("macos") else "F11"


static func desktop() -> bool:
    return OS.has_feature("pc") and not OS.has_feature("web")


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    if not desktop():
        return
    Save.load_data()
    DisplayServer.window_set_min_size(Vector2i(960, 540))
    if bool(Save.data["plein"]) and OS.has_feature("template"):
        show_full(true)


static func show_full(on: bool) -> void:
    DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
    if not on:
        var room := DisplayServer.screen_get_usable_rect()
        var area := Vector2i(1280, 720).min(room.size - Vector2i(40, 80))
        DisplayServer.window_set_size(area)
        DisplayServer.window_set_position(room.position + (room.size - area) / 2)


static func toggle() -> void:
    Save.data["plein"] = not is_full()
    show_full(Save.data["plein"])
    Save.store()


static func is_full() -> bool:
    return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


func _input(event: InputEvent) -> void:
    if desktop() and event is InputEventKey and event.pressed and not event.echo:
        var mac: bool = event.keycode == KEY_F and event.ctrl_pressed and event.meta_pressed
        if mac or event.keycode == KEY_F11 or event.keycode == KEY_ENTER and event.alt_pressed:
            toggle()
            get_viewport().set_input_as_handled()
