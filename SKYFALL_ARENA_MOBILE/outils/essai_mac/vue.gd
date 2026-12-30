extends SceneTree
# Essai automatique : photo du lobby, puis d'une partie. Lancé par .github/workflows/essai_mac.yml.

func _initialize() -> void:
    _run()


# Sur la sortie d'erreur : rien n'est perdu si l'essai est coupé
func _say(a: Variant, b: Variant = "", c: Variant = "", d: Variant = "", e: Variant = "", f: Variant = "", g: Variant = "", h: Variant = "") -> void:
    printerr("ESSAI ", snappedf(Time.get_ticks_msec() / 1000.0, 0.1), " s : ", a, b, c, d, e, f, g, h)


func _wait(seconds: float) -> void:
    var end := Time.get_ticks_msec() + int(seconds * 1000)
    while Time.get_ticks_msec() < end:
        await process_frame


func _photo(title: String) -> void:
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(OS.get_environment("SORTIE") + "/" + title + ".png")


func _run() -> void:
    _say("", OS.get_name(), " ", Engine.get_architecture_name(), " ", RenderingServer.get_video_adapter_name(), " ", RenderingServer.get_video_adapter_api_version())
    _say("réseau présent : ", ClassDB.class_exists("WebRTCLibPeerConnection"))
    change_scene_to_file("res://scenes/Main.tscn")
    await _wait(8.0)
    await _photo("lobby")
    _say("lobby, images par seconde : ", Engine.get_frames_per_second())
    current_scene._open("reglages")
    await _wait(1.0)
    await _photo("reglages")
    current_scene._play()
    await _wait(15.0)
    await _photo("partie")
    _say("partie, images par seconde : ", Engine.get_frames_per_second(), ", combattants : ", current_scene.fighters.size())
    quit()
