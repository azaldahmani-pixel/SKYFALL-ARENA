extends Node3D
# Lobby : personnage devant l'île, onglets en haut, modes et bouton JOUER en bas.

const Save := preload("res://scripts/save.gd")
const Ui := preload("res://scripts/ui.gd")
const MiseAJour := preload("res://scripts/miseajour.gd")
const Fluidite := preload("res://scripts/fluidite.gd")
const Ecran := preload("res://scripts/ecran.gd")
const Kit := preload("res://scripts/kit.gd")
const Skins := preload("res://scripts/skins.gd")
const Items := preload("res://scripts/items.gd")
const Gliders := preload("res://scripts/gliders.gd")
const Character := preload("res://scripts/character.gd")
const SkyMaker := preload("res://scripts/sky.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Reliques := preload("res://scripts/reliques.gd")
const Biomes := preload("res://scripts/biomes.gd")
const Net := preload("res://scripts/reseau.gd")

const TABS := [["jouer", "JOUER"], ["casier", "CASIER"], ["boutique", "BOUTIQUE"], ["reliques", "RELIQUES"], ["defis", "DÉFIS"], ["carriere", "CARRIÈRE"], ["reglages", "RÉGLAGES"]]

var hero: Character
var _mates: Array[Character] = []
var _flyers: Array[Dictionary] = []
var _camera := Camera3D.new()
var _back := TextureRect.new()
var _root := Control.new()
var _content := Control.new()
var _tabs := {}
var _coins: Label
var _menu: Control
var _tab := "jouer"
var _time := 0.0
var _emote := "pose"
var _emote_time := 0.0
var _show_glider := false
var _audio := AudioStreamPlayer.new()
var _music := AudioStreamPlayer.new()
var _drag := false
var _spin := 0.0
var _entry := ""              # code de salon en cours de saisie
var _keypad := false
var _live := false            # le panneau affiche un salon ouvert


func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    Save.load_data()
    get_viewport().scaling_3d_scale = 1.0 if Save.high() else clampf(720.0 / maxf(1.0, DisplayServer.window_get_size().y), 0.4, 1.0)
    # Le lobby est petit : toujours en belle matière
    Kit.quality(true)
    Engine.max_fps = 60 if OS.has_feature("mobile") else 0
    _make_scene()
    add_child(_audio)
    add_child(_music)
    var song: AudioStreamOggVorbis = load("res://assets/sons/musique.ogg")
    song.loop = true
    _music.stream = song
    _music.volume_db = -13.0
    _music.play()
    _make_ui()
    var checker := MiseAJour.new()
    checker.known.connect(func() -> void:
        if MiseAJour.available() and _tab == "jouer" and not (_menu and _menu.visible):
            _open("jouer", false))
    add_child(checker)
    if Net.current:
        Net.current.back_to_room()
        _watch_net()
        _open("ligne")
    elif Net.last_error != "":
        _open("ligne")
    else:
        _open("jouer")


func _exit_tree() -> void:
    Save.store()


# ---------- Décor ----------

func _make_scene() -> void:
    # Panorama de l'île en fond, derrière la 3D
    var behind := CanvasLayer.new()
    behind.layer = -10
    add_child(behind)
    _back.texture = load("res://assets/images/lobby.jpg")
    _back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _back.offset_left = -40
    _back.offset_right = 40
    _back.offset_top = -24
    _back.offset_bottom = 24
    _back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    behind.add_child(_back)
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_CANVAS
    env.background_canvas_max_layer = -10
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.66, 0.76, 1.0)
    env.ambient_light_energy = 0.55
    world.environment = env
    add_child(world)
    for q: Array in [[Vector3(-38, 150, 0), Color(1, 0.93, 0.8), 0.95, true], [Vector3(-18, -35, 0), Color(0.35, 0.8, 1.0), 0.55, false]]:
        var sun := DirectionalLight3D.new()
        sun.rotation_degrees = q[0]
        sun.light_color = q[1]
        sun.light_energy = q[2]
        sun.shadow_enabled = q[3]
        sun.directional_shadow_max_distance = 16.0
        sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
        sun.shadow_normal_bias = 1.5
        add_child(sun)

    # Promontoire fleuri au premier plan
    var kit := Kit.new()
    var grass := Color(0.42, 0.74, 0.32)
    kit.loft([[Vector3(0, -3.6, 0), 2.6, 2.0, Color(0.36, 0.3, 0.42)], [Vector3(0.2, -1.6, 0), 4.3, 3.0, Color(0.5, 0.42, 0.42)], [Vector3(0, -0.45, 0), 5.0, 3.5, Color(0.58, 0.47, 0.4)], [Vector3(0, -0.12, 0), 5.2, 3.65, grass.darkened(0.2)], [Vector3(0, 0, 0), 4.9, 3.4, grass], [Vector3(0, 0.02, 0), 2.0, 1.6, grass.lightened(0.08)]], 30)
    for i in 70:
        var a := i * 2.4
        var r := 1.5 + fmod(i * 0.77, 3.1)
        var p := Vector3(cos(a) * r, 0, sin(a) * r * 0.68)
        if absf(p.x) < 1.0 and p.z < 0.6 and p.z > -1.4:
            continue
        if i % 5 == 0:
            kit.tube([p, p + Vector3(0, 0.2, 0)], [0.012, 0.01], Color(0.3, 0.6, 0.28), 4)
            kit.ball(p + Vector3(0, 0.22, 0), Vector3(0.05, 0.028, 0.05), [Color(1, 0.5, 0.65), Color(1, 0.9, 0.4), Color(0.75, 0.55, 1)][i % 3], 7, 4)
        else:
            for k in 4:
                var d := Vector3(cos(k * 1.6 + i), 0, sin(k * 1.6 + i))
                kit.tube([p + d * 0.03, p + d * 0.06 + Vector3(0, 0.12, 0), p + d * 0.13 + Vector3(0, 0.2, 0)], [0.018, 0.014, 0.001], grass.darkened(0.12), 3, Kit.MATTE, 0.4, Color(0.7, 0.9, 0.42))
    for q: Array in [[-3.6, 1.2, 0.5], [3.7, 1.0, 0.62], [-4.3, -0.4, 0.3], [4.35, -0.5, 0.34]]:
        var c := Vector3(q[0], 0, q[1])
        var s: float = q[2]
        kit.loft([[c + Vector3(0, -0.1, 0), s, s * 0.8, Color(0.5, 0.5, 0.56)], [c + Vector3(0, s * 0.5, 0), s * 1.05, s * 0.85, Color(0.6, 0.6, 0.66)], [c + Vector3(0.05, s * 1.05, 0), s * 0.5, s * 0.4, Color(0.72, 0.72, 0.78)]], 8)
    for q: Array in [[-2.75, 1.75, 0.9], [-3.05, 1.45, 0.6], [3.0, 1.7, 0.75]]:
        var c := Vector3(q[0], 0, q[1])
        kit.loft([[c, 0.09, 0.09, Color(0.3, 0.6, 0.9)], [c + Vector3(0.05, q[2] * 0.7, 0), 0.14, 0.14, Color(0.4, 0.9, 1.0)], [c + Vector3(0.08, q[2], 0), 0.005, 0.005, Color.WHITE]], 6, Vector3.RIGHT, Vector3.BACK, Kit.GLOW)
    var ground := MeshInstance3D.new()
    ground.mesh = kit.commit()
    add_child(ground)
    var crate := MeshInstance3D.new()
    crate.mesh = _crate()
    crate.position = Vector3(-1.75, 0, 0.85)
    crate.rotation.y = 0.5
    add_child(crate)
    var rifle := MeshInstance3D.new()
    rifle.mesh = Items.mesh_of(Items.weapon("sniper", 3))[0]
    rifle.position = Vector3(-1.62, 0.72, 0.62)
    rifle.rotation = Vector3(0.0, 1.9, 1.45)
    rifle.scale = Vector3.ONE * 1.1
    add_child(rifle)

    hero = Character.new()
    add_child(hero)
    hero.set_skin(Save.data["skin"])
    hero.glider.build(Save.data["glider"])
    add_child(_camera)
    _camera.fov = 34.0
    _camera.make_current()
    # Combattants qui planent au loin
    var skins := Skins.LIST.keys()
    var gliders := Gliders.LIST.keys()
    for i in 4:
        var flyer := Character.new()
        add_child(flyer)
        flyer.set_skin(skins[(i * 2 + 1) % skins.size()])
        flyer.glider.build(gliders[(i + 1) % 4])
        flyer.pose = "plane"
        flyer.on_floor = false
        _flyers.append({"node": flyer, "t": i * 0.27, "side": -1.0 if i % 2 else 1.0, "y": 2.7 + (i % 3) * 0.8, "z": 15.0 + i * 4.0})


func _crate() -> ArrayMesh:
    var kit := Kit.new()
    var wood := Color(0.62, 0.42, 0.26)
    kit.box(Vector3(0, 0.33, 0), Vector3(0.95, 0.66, 0.66), wood, 0.03)
    for x: float in [-0.42, 0.42]:
        kit.box(Vector3(x, 0.33, 0), Vector3(0.12, 0.7, 0.7), Color(0.25, 0.3, 0.42), 0.02, Kit.METAL)
    kit.box(Vector3(0, 0.36, -0.34), Vector3(0.26, 0.2, 0.03), Ui.CYAN, 0.02, Kit.GLOW)
    return kit.commit()


func _process(delta: float) -> void:
    _time += delta
    _emote_time -= delta
    if _emote_time <= 0.0:
        _emote = "pose"
    var preview := _tab != "jouer"
    if _tab == "ligne" and Net.current == null and _live:
        _live = false
        _open("ligne")
    if _show_glider and preview:
        hero.pose = "plane"
        hero.emote = ""
        hero.on_floor = false
        hero.position.y = lerpf(hero.position.y, 0.55, delta * 5.0)
    else:
        hero.pose = "sol"
        hero.on_floor = true
        hero.emote = _emote
        hero.position.y = lerpf(hero.position.y, 0.0, delta * 9.0)
    hero.update(delta)
    if not _drag:
        _spin = lerp_angle(_spin, 0.0, 1.0 - exp(-delta * 1.2))
    hero.rotation.y = 0.12 + _spin
    for i in _mates.size():
        _mates[i].emote = _emote
        _mates[i].update(delta)
    for f in _flyers:
        f["t"] = fmod(f["t"] + delta * 0.022, 1.0)
        var node: Character = f["node"]
        var side: float = f["side"]
        node.position = Vector3((f["t"] - 0.5) * 46.0 * side, f["y"] - f["t"] * 2.2, f["z"])
        node.rotation.y = -side * PI / 2.0
        node.move = Vector3(0, -5, -12)
        node.glider.target = 1.0 if f["t"] > 0.06 else 0.0
        if f["t"] < 0.02:
            node.glider.open = 0.0
        node.update(delta)
    # Caméra vivante : léger flottement, parallaxe avec le fond
    var sway := Vector2(sin(_time * 0.33), cos(_time * 0.27))
    var wide := _show_glider and preview
    var goal := Vector3(-1.25 if preview else 0.0, 1.35 if not wide else 1.9, -6.0 if not wide else -10.0)
    if _mates.size() > 2 and not preview:
        goal.z = -7.2
    goal += Vector3(sway.x * 0.12, sway.y * 0.05, 0)
    _camera.position = _camera.position.lerp(goal, 1.0 - exp(-delta * 5.0)) if _time > 0.1 else goal
    _camera.look_at(Vector3(_camera.position.x * 0.92, 1.2 if not wide else 1.75, 0))
    _back.position = Vector2(-40 + sway.x * 14.0, -24 + sway.y * 7.0)


func _unhandled_input(event: InputEvent) -> void:
    # Faire tourner le personnage au doigt ou à la souris
    if event is InputEventMouseButton:
        _drag = event.pressed
        if event.pressed and _menu and _menu.visible:
            _toggle_menu()
    elif event is InputEventMouseMotion and _drag:
        _spin += event.relative.x * 0.01


func _update_mates() -> void:
    for mate in _mates:
        mate.queue_free()
    _mates.clear()
    if _tab != "jouer":
        return
    var ids := Skins.LIST.keys()
    ids.erase(Save.data["skin"])
    var spots := [Vector3(1.05, 0, 0.55), Vector3(-1.05, 0, 0.55), Vector3(1.95, 0, 1.15), Vector3(-2.0, 0, 1.3)]
    for i in int(Save.mode()["team"]) - 1:
        var mate := Character.new()
        add_child(mate)
        mate.set_skin(ids[(i * 3 + 2) % ids.size()])
        mate.position = spots[i]
        mate.rotation.y = 0.1 - spots[i].x * 0.12
        _mates.append(mate)


# ---------- Interface ----------

func _click() -> void:
    _audio.stream = Sounds.stream("clic")
    _audio.play()


func _make_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    _root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(_root)
    # Dégradés haut et bas pour la lisibilité
    for top: bool in [true, false]:
        var shade := TextureRect.new()
        var gradient := GradientTexture2D.new()
        var ramp := Gradient.new()
        ramp.set_color(0, Color(0.07, 0.075, 0.13, 0.9))
        ramp.set_color(1, Color(0.07, 0.075, 0.13, 0.0))
        gradient.gradient = ramp
        gradient.fill_from = Vector2(0, 0 if top else 1)
        gradient.fill_to = Vector2(0, 1 if top else 0)
        shade.texture = gradient
        shade.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
        shade.offset_bottom = 130 if top else 0
        shade.offset_top = 0 if top else -190
        shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _root.add_child(shade)
    _content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _content.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root.add_child(_content)

    # Barre du haut : onglets, niveau, pièces
    var bar := HBoxContainer.new()
    bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    bar.offset_left = 36
    bar.offset_right = -36
    bar.offset_top = 12
    bar.offset_bottom = 64
    bar.add_theme_constant_override("separation", 2)
    bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root.add_child(bar)
    for tab: Array in TABS:
        var id: String = tab[0]
        var button := Ui.button(tab[1], 17, Ui.TILE, func() -> void: _click(); _open(id), Color.WHITE, 0, id if id != "reliques" else "relique")
        button.size_flags_vertical = Control.SIZE_EXPAND_FILL
        bar.add_child(button)
        _tabs[id] = button
    var space := Control.new()
    space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    space.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bar.add_child(space)
    # Niveau et progression vers le suivant
    var level := VBoxContainer.new()
    level.alignment = BoxContainer.ALIGNMENT_CENTER
    level.add_theme_constant_override("separation", 3)
    level.custom_minimum_size.x = 84
    level.add_child(Ui.label("Niveau %d" % Save.level(), 16, Ui.PAPER, true))
    level.add_child(_meter(int(Save.data["xp"]) % 500, 500, 6, Ui.YELLOW))
    bar.add_child(level)
    var gap := Control.new()
    gap.custom_minimum_size.x = 18
    bar.add_child(gap)
    var coin := Panel.new()
    coin.custom_minimum_size = Vector2(20, 20)
    coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    var round := Ui.box(Ui.YELLOW, 10, Color(0.8, 0.5, 0.08), 3)
    round.set_corner_radius_all(10)
    round.corner_detail = 8
    coin.add_theme_stylebox_override("panel", round)
    bar.add_child(coin)
    var small := Control.new()
    small.custom_minimum_size.x = 6
    bar.add_child(small)
    _coins = Ui.label("", 22, Ui.PAPER, true)
    _coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    bar.add_child(_coins)
    if Ecran.desktop():
        var edge := Control.new()
        edge.custom_minimum_size.x = 14
        bar.add_child(edge)
        var leave := Ui.button("", 17, Ui.TILE, func() -> void:
            Save.store()
            get_tree().quit(), Color.WHITE, 0, "fermer")
        leave.tooltip_text = "Quitter le jeu"
        leave.size_flags_vertical = Control.SIZE_EXPAND_FILL
        bar.add_child(leave)


func _meter(value: float, top: float, height: int, tint: Color) -> ProgressBar:
    var bar := ProgressBar.new()
    bar.max_value = top
    bar.value = value
    bar.show_percentage = false
    bar.custom_minimum_size.y = height
    bar.add_theme_stylebox_override("background", Ui.box(Color(1, 1, 1, 0.14), 0))
    bar.add_theme_stylebox_override("fill", Ui.box(tint, 0))
    bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return bar


func _open(tab: String, animate := true) -> void:
    if tab == "jouer" and Net.current:
        tab = "ligne"
    if tab != "ligne" and Net.current:
        Net.close()
    _live = Net.current != null
    _tab = tab
    _show_glider = false
    _menu = null
    _coins.text = str(int(Save.data["coins"]))
    for id: String in _tabs:
        var on := id == tab
        var button: Button = _tabs[id]
        for state: String in ["normal", "hover", "pressed"]:
            var style := Ui.box(Color(1, 1, 1, 0.08 if state != "normal" else 0.0), 0)
            style.border_color = Ui.YELLOW
            style.border_width_bottom = 4 if on else 0
            style.content_margin_left = 11
            style.content_margin_right = 11
            button.add_theme_stylebox_override(state, style)
        var ink := Ui.PAPER if on else Color(0.84, 0.86, 0.92)
        for state: String in ["font_color", "font_hover_color", "font_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
            button.add_theme_color_override(state, Ui.YELLOW if on and state.begins_with("icon") else ink)
    for child in _content.get_children():
        child.queue_free()
    _update_mates()
    hero.set_skin(Save.data["skin"])
    hero.glider.build(Save.data["glider"])
    hero.glider.open = 0.0
    hero.glider.fold()
    call("_tab_" + tab)
    if not animate:
        return
    _content.modulate.a = 0.0
    create_tween().tween_property(_content, "modulate:a", 1.0, 0.2)


# --- Jouer ---

func _tab_jouer() -> void:
    var brand := VBoxContainer.new()
    brand.position = Vector2(46, 92)
    brand.add_theme_constant_override("separation", -30)
    brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _content.add_child(brand)
    for row: Array in [["SKYFALL", 86, Ui.PAPER], ["ARENA", 86, Ui.YELLOW]]:
        var label := Ui.label(row[0], row[1], row[2], true)
        label.add_theme_color_override("font_shadow_color", Color(0.07, 0.075, 0.13, 0.8))
        label.add_theme_constant_override("shadow_offset_x", 0)
        label.add_theme_constant_override("shadow_offset_y", 5)
        brand.add_child(label)

    if MiseAJour.available():
        var update := Ui.button("Mise à jour %s : télécharger" % MiseAJour.latest, 20, Ui.CORAL, func() -> void:
            _click()
            OS.shell_open(MiseAJour.SITE + "#installer"), Ui.PAPER, 12)
        update.position = Vector2(48, 286)
        update.custom_minimum_size = Vector2(400, 54)
        _content.add_child(update)

    # Défi le plus avancé
    var best := ""
    var ratio := -1.0
    for id: String in Save.QUESTS:
        var r := float(Save.data["quests"][id]["count"]) / _goal(id)
        if r > ratio:
            ratio = r
            best = id
    var quest := _quest_card(best)
    _anchor(quest, 0.0, 1.0, Rect2(48, -200, 400, 92))
    _content.add_child(quest)
    var dance := Ui.button("Danser", 21, Ui.TILE, func() -> void:
        _click()
        _emote = ["groove", "victoire", "vague"].pick_random()
        _emote_time = 6.0, Ui.PAPER, 12, "danse")
    _anchor(dance, 0.0, 1.0, Rect2(48, -92, 158, 56))
    _content.add_child(dance)
    var change := Ui.button("Changer de tenue", 21, Ui.TILE, func() -> void: _click(); _open("casier"), Ui.PAPER, 12, "casier")
    _anchor(change, 0.0, 1.0, Rect2(216, -92, 232, 56))
    _content.add_child(change)

    # Mode de jeu, flèche, puis gros bouton JOUER
    var mode := Save.mode()
    var play := Ui.button("JOUER", 50, Ui.YELLOW, _play, Ui.NAVY, 18, "jouer")
    _anchor(play, 1.0, 1.0, Rect2(-418, -122, 370, 88))
    var online := Ui.button("Jouer en ligne", 25, Color(0.24, 0.42, 0.74), func() -> void: _click(); _open("ligne"), Ui.PAPER, 14, "ligne")
    _anchor(online, 1.0, 1.0, Rect2(-418, -296, 370, 62))
    _content.add_child(online)
    _content.add_child(play)
    var picker := _mode_card(mode, false)
    picker.pressed.connect(_toggle_menu)
    _anchor(picker, 1.0, 1.0, Rect2(-418, -222, 370, 90))
    _content.add_child(picker)
    var tri := Polygon2D.new()
    tri.polygon = PackedVector2Array([Vector2(-13, 8), Vector2(13, 8), Vector2(0, -10)])
    tri.color = Ui.YELLOW
    tri.position = Vector2(336, 45)
    tri.name = "Triangle"
    picker.add_child(tri)

    # Menu déroulant vers le haut
    _menu = VBoxContainer.new()
    (_menu as VBoxContainer).add_theme_constant_override("separation", 8)
    (_menu as VBoxContainer).alignment = BoxContainer.ALIGNMENT_END
    _anchor(_menu, 1.0, 1.0, Rect2(-418, -132 - 4 * 98, 370, 4 * 98))
    _menu.visible = false
    _menu.set_meta("caches", [online, picker])
    _menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _content.add_child(_menu)
    for i in Save.MODES.size():
        var card := _mode_card(Save.MODES[i], i == int(Save.data["mode"]))
        card.custom_minimum_size = Vector2(370, 90)
        card.pressed.connect(func() -> void:
            Save.data["mode"] = i
            _open("jouer"))
        _menu.add_child(card)


func _anchor(node: Control, x: float, y: float, rect: Rect2) -> void:
    node.anchor_left = x
    node.anchor_right = x
    node.anchor_top = y
    node.anchor_bottom = y
    node.offset_left = rect.position.x
    node.offset_top = rect.position.y
    node.offset_right = rect.end.x
    node.offset_bottom = rect.end.y


func _mode_card(mode: Dictionary, active: bool) -> Button:
    var card := Ui.button("", 20, Ui.YELLOW if active else Ui.TILE, _click)
    card.clip_contents = true
    var art := TextureRect.new()
    art.texture = load("res://assets/images/mode_%s.jpg" % mode["id"])
    art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    art.offset_left = 3
    art.offset_top = 3
    art.offset_right = -3
    art.offset_bottom = -5
    art.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.add_child(art)
    var shade := TextureRect.new()
    var gradient := GradientTexture2D.new()
    var ramp := Gradient.new()
    ramp.set_color(0, Color(0.07, 0.075, 0.13, 0.94))
    ramp.set_color(1, Color(0.07, 0.075, 0.13, 0.0))
    gradient.gradient = ramp
    shade.texture = gradient
    shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.offset_left = 3
    shade.offset_top = 3
    shade.offset_right = -3
    shade.offset_bottom = -5
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.add_child(shade)
    var title := Ui.label(mode["name"], 27, Color.WHITE, true)
    title.position = Vector2(20, 14)
    card.add_child(title)
    var text := Ui.label(mode["text"], 15, Ui.MUTED)
    text.position = Vector2(20, 52)
    card.add_child(text)
    return card


func _toggle_menu() -> void:
    if _menu == null:
        return
    var opening := not _menu.visible
    for node: Control in _menu.get_meta("caches"):
        node.visible = not opening
    _menu.visible = true
    var tween := create_tween().set_parallel()
    var cards := _menu.get_children()
    for i in cards.size():
        var card: Control = cards[i]
        var delay := (cards.size() - 1 - i) * 0.045
        card.modulate.a = 0.0 if opening else 1.0
        card.pivot_offset = Vector2(185, 90)
        card.scale = Vector2(1, 0.3) if opening else Vector2.ONE
        tween.tween_property(card, "modulate:a", 1.0 if opening else 0.0, 0.14).set_delay(delay)
        tween.tween_property(card, "scale", Vector2.ONE if opening else Vector2(1, 0.3), 0.2).set_delay(delay).set_trans(Tween.TRANS_BACK if opening else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    if not opening:
        var menu := _menu
        tween.chain().tween_callback(func() -> void:
            if is_instance_valid(menu):
                menu.visible = false)
    for node in _content.find_children("Triangle", "Polygon2D", true, false):
        create_tween().tween_property(node, "rotation", PI if opening else 0.0, 0.2)


func _play() -> void:
    _click()
    Save.store()
    # Écran de chargement : la création de l'île prend un instant
    var cover := TextureRect.new()
    cover.texture = load("res://assets/images/mode_%s.jpg" % Save.mode()["id"])
    cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _root.add_child(cover)
    var shade := TextureRect.new()
    var gradient := GradientTexture2D.new()
    var ramp := Gradient.new()
    ramp.set_color(0, Color(0.07, 0.075, 0.13, 0.96))
    ramp.set_color(1, Color(0.07, 0.075, 0.13, 0.0))
    ramp.set_offset(0, 0.12)
    gradient.gradient = ramp
    gradient.fill_from = Vector2(0, 1)
    gradient.fill_to = Vector2(0, 0.2)
    shade.texture = gradient
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    cover.add_child(shade)
    var tips := ["Le grappin s'accroche aux arbres, aux toits et aux îlots volants.", "Les reliques attendent dans les sanctuaires : cherche les colonnes de lumière.", "Près d'un cristal, ton énergie de forge remonte très vite.", "Les colonnes de vent te portent jusqu'en haut des toits et des îlots.", "Saute pendant le grappin pour garder ton élan.", "Dix secondes de sprint, dix secondes de souffle : garde-en pour fuir.", "Sur la Mer de Glace, saute de plaque en plaque : l'eau gèle.", "Dans les Jardins Suspendus, la gravité est presque nulle.", "Plaine d'Orage : éloigne-toi d'un pylône qui se met à briller.", "L'Égide miroir renvoie les balles à celui qui les tire.", "Le Sablier d'Éon te rend la vie que tu avais quatre secondes plus tôt."]
    var column := VBoxContainer.new()
    _anchor(column, 0.0, 1.0, Rect2(56, -190, 1100, 150))
    column.alignment = BoxContainer.ALIGNMENT_END
    cover.add_child(column)
    for row: Label in [Ui.label("On décolle…", 20, Ui.YELLOW), Ui.label(Save.mode()["name"], 64, Ui.PAPER, true), Ui.label(tips.pick_random(), 20, Ui.PAPER)]:
        column.add_child(row)
    await get_tree().process_frame
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    get_tree().change_scene_to_file("res://scenes/Game.tscn")


# --- En ligne ---

func _watch_net() -> void:
    Net.current.changed.connect(func() -> void:
        if _tab == "ligne" and not _typing():
            _open("ligne", false))


func _typing() -> bool:
    return get_viewport().gui_get_focus_owner() is LineEdit


func _connect_to(action: String, room := "") -> void:
    _click()
    Net.open(get_tree(), action, room)
    if Net.current:
        _watch_net()
    _open("ligne")


func _tab_ligne() -> void:
    var net := Net.current
    if net and net.state != "connexion":
        _room(net)
        return
    var column := _panel("JOUER EN LIGNE")
    if net:
        column.add_child(Ui.label(net.text, 26, Ui.YELLOW))
        column.add_child(Ui.label("Cela prend quelques secondes.", 17, Ui.MUTED))
        column.add_child(_wide_button("ANNULER", Color(0.55, 0.23, 0.23), func() -> void:
            _click()
            Net.close()
            _open("ligne")))
        return
    if Net.last_error != "":
        column.add_child(_note(Net.last_error, 18, Color(1.0, 0.62, 0.55)))
    if _keypad:
        _code_pad(column)
        return
    var name_row := HBoxContainer.new()
    name_row.add_theme_constant_override("separation", 10)
    column.add_child(name_row)
    var title := Ui.label("Ton pseudo", 20)
    name_row.add_child(title)
    var field := LineEdit.new()
    field.text = Save.data["nom"]
    field.max_length = 12
    field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    field.custom_minimum_size.y = 48
    field.add_theme_font_override("font", Ui.title_font())
    field.add_theme_font_size_override("font_size", 23)
    var frame := Ui.box(Color(0, 0, 0, 0.4), 8, Color(1, 1, 1, 0.25), 2)
    frame.content_margin_left = 14
    field.add_theme_stylebox_override("normal", frame)
    field.text_changed.connect(func(value: String) -> void: Save.data["nom"] = Net.clean(value))
    field.text_submitted.connect(func(_value: String) -> void: field.release_focus())
    name_row.add_child(field)
    var dice := Ui.button("AU HASARD", 17, Ui.TILE, func() -> void:
        _click()
        Save.data["nom"] = Save.random_name()
        field.text = Save.data["nom"])
    dice.custom_minimum_size = Vector2(130, 48)
    name_row.add_child(dice)
    var modes := HBoxContainer.new()
    modes.add_theme_constant_override("separation", 8)
    column.add_child(modes)
    for i in Save.MODES.size():
        var on := int(Save.data["mode"]) == i
        var pick := Ui.button(Save.MODES[i]["name"], 17, Ui.YELLOW if on else Ui.TILE, func() -> void:
            _click()
            Save.data["mode"] = i
            _open("ligne", false), Ui.NAVY if on else Color.WHITE)
        pick.custom_minimum_size.y = 50
        pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        modes.add_child(pick)
    var quick := _wide_button("PARTIE RAPIDE", Ui.YELLOW, func() -> void: _connect_to("rapide"), Ui.NAVY)
    quick.custom_minimum_size.y = 80
    column.add_child(quick)
    column.add_child(_wide_button("CRÉER UN SALON POUR MES AMIS", Color(0.24, 0.42, 0.74), func() -> void: _connect_to("creer")))
    column.add_child(_wide_button("REJOINDRE AVEC UN CODE", Ui.TILE, func() -> void:
        _click()
        _keypad = true
        _entry = ""
        Net.last_error = ""
        _open("ligne", false)))
    column.add_child(_note("Les places vides sont prises par des bots. Les appareils se connectent directement entre eux : ceux qui jouent avec toi peuvent techniquement voir ton adresse IP. Joue avec des gens en qui tu as confiance.", 14, Ui.MUTED))


func _note(text: String, size: int, tint: Color) -> Label:
    var label := Ui.label(text, size, tint)
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.custom_minimum_size.x = 200
    return label


func _wide_button(text: String, tint: Color, action: Callable, ink := Color.WHITE) -> Button:
    var button := Ui.button(text, 23, tint, action, ink)
    button.custom_minimum_size.y = 58
    return button


# Clavier à l'écran : marche partout, même dans un navigateur de téléphone.
func _code_pad(column: VBoxContainer) -> void:
    var shown := Ui.label("", 46, Ui.YELLOW, true)
    shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    var join := _wide_button("REJOINDRE", Ui.YELLOW, func() -> void:
        if _entry.length() == 5:
            _keypad = false
            _connect_to("rejoindre", _entry), Ui.NAVY)
    var refresh := func() -> void:
        shown.text = " ".join((_entry + "_____").substr(0, 5).split(""))
        join.disabled = _entry.length() < 5
    column.add_child(shown)
    var grid := GridContainer.new()
    grid.columns = 8
    grid.add_theme_constant_override("h_separation", 7)
    grid.add_theme_constant_override("v_separation", 7)
    column.add_child(grid)
    for letter in Net.LETTERS + "<":
        var key := Ui.button(letter if letter != "<" else "EFF.", 23 if letter != "<" else 16, Ui.TILE, func() -> void:
            _click()
            if letter == "<":
                _entry = _entry.left(-1)
            elif _entry.length() < 5:
                _entry += letter
            refresh.call())
        key.custom_minimum_size = Vector2(60, 56)
        key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        grid.add_child(key)
    column.add_child(join)
    column.add_child(_wide_button("RETOUR", Color(0.3, 0.31, 0.38), func() -> void:
        _click()
        _keypad = false
        _open("ligne", false)))
    refresh.call()


func _room(net: Net) -> void:
    var column := _panel("SALON PUBLIC" if net.public else "SALON  " + " ".join(net.code.split("")))
    column.add_child(_note("On attend d'autres joueurs, la partie démarre toute seule." if net.public else "Donne ce code à tes amis : ils touchent JOUER EN LIGNE, puis REJOINDRE AVEC UN CODE.", 17, Ui.MUTED))
    column.add_child(Ui.label("%s   –   %d / %d joueurs" % [net.mode()["name"], net.players.size(), net.capacity()], 22, Ui.PAPER, true))
    var list := _scroll(column)
    for info: Dictionary in net.players:
        var card := PanelContainer.new()
        var style := Ui.box(Ui.TILE, 9, Ui.YELLOW if info["id"] == net.my_id else Color.TRANSPARENT, 2)
        style.set_content_margin_all(6)
        card.add_theme_stylebox_override("panel", style)
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 12)
        card.add_child(row)
        var face := TextureRect.new()
        face.texture = load("res://assets/images/skin_%s.png" % (info["skin"] if Skins.LIST.has(info["skin"]) else "nova"))
        face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        face.custom_minimum_size = Vector2(46, 46)
        row.add_child(face)
        var who := Ui.label(Net.clean(str(info["nom"])), 22, Color.WHITE, true)
        who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(who)
        row.add_child(Ui.label("HÔTE" if info["id"] == 1 else "", 16, Ui.YELLOW))
        list.add_child(card)
    if net.countdown >= 0.0:
        column.add_child(Ui.label("Départ dans %d s" % ceili(net.countdown), 24, Ui.YELLOW, true))
    if net.hosting:
        if not net.public:
            var rules := HBoxContainer.new()
            rules.add_theme_constant_override("separation", 8)
            column.add_child(rules)
            for i in Save.MODES.size():
                var on: bool = Save.MODES[i]["id"] == net.mode_id
                var pick := Ui.button(Save.MODES[i]["name"], 15, Ui.YELLOW if on else Ui.TILE, func() -> void:
                    _click()
                    Save.data["mode"] = i
                    net.set_rules(Save.MODES[i]["id"], net.together), Ui.NAVY if on else Color.WHITE)
                pick.custom_minimum_size.y = 46
                pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
                rules.add_child(pick)
            column.add_child(_wide_button("ÉQUIPES : " + ("ENSEMBLE CONTRE LES BOTS" if net.together else "LES UNS CONTRE LES AUTRES"), Color(0.36, 0.28, 0.6), func() -> void:
                _click()
                net.set_rules(net.mode_id, not net.together)))
        var go := _wide_button("LANCER LA PARTIE", Ui.YELLOW, func() -> void:
            _click()
            net.start(), Ui.NAVY)
        go.custom_minimum_size.y = 72
        column.add_child(go)
    else:
        column.add_child(Ui.label("L'hôte va lancer la partie…", 20, Ui.YELLOW))
    column.add_child(_wide_button("QUITTER LE SALON", Color(0.55, 0.23, 0.23), func() -> void:
        _click()
        Net.close()
        _open("jouer")))


# --- Casier et boutique ---

func _panel(title: String) -> VBoxContainer:
    var panel := PanelContainer.new()
    panel.anchor_left = 0.47
    panel.anchor_right = 1.0
    panel.anchor_bottom = 1.0
    panel.offset_top = 92
    panel.offset_right = -36
    panel.offset_bottom = -30
    var style := Ui.box(Ui.INK, 14)
    style.set_content_margin_all(20)
    panel.add_theme_stylebox_override("panel", style)
    _content.add_child(panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    panel.add_child(column)
    column.add_child(Ui.label(title, 36, Color.WHITE, true))
    return column


func _scroll(column: VBoxContainer) -> VBoxContainer:
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    column.add_child(scroll)
    var list := VBoxContainer.new()
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    list.add_theme_constant_override("separation", 10)
    scroll.add_child(list)
    return list


func _tab_casier() -> void:
    _catalog("CASIER", true)


func _tab_boutique() -> void:
    _catalog("BOUTIQUE", false)


func _catalog(title: String, locker: bool) -> void:
    var column := _panel(title)
    column.add_child(Ui.label("Touche un objet pour l'équiper." if locker else "Les pièces se gagnent en jouant, jamais avec de l'argent réel.", 16, Ui.MUTED))
    var list := _scroll(column)
    for kind: Array in [["PERSONNAGES", Skins.LIST, "skin", "skins"], ["PLANEURS", Gliders.LIST, "glider", "gliders"]]:
        var ids := []
        for id: String in kind[1]:
            if (id in Save.data[kind[3]]) == locker:
                ids.append(id)
        if ids.is_empty():
            continue
        list.add_child(Ui.label(kind[0], 22, Ui.PAPER, true))
        var grid := GridContainer.new()
        grid.columns = 4 if get_viewport().get_visible_rect().size.x > 1400 else 3
        grid.add_theme_constant_override("h_separation", 10)
        grid.add_theme_constant_override("v_separation", 10)
        list.add_child(grid)
        for id: String in ids:
            grid.add_child(_item_card(id, kind, locker))
    if not locker and list.get_child_count() == 0:
        list.add_child(Ui.label("Tu as déjà tout ! Bravo, collectionneur.", 22, Ui.YELLOW))


func _item_card(id: String, kind: Array, locker: bool) -> Button:
    var info: Dictionary = kind[1][id]
    var tint: Color = Items.RARITY[info["rarity"]]["color"]
    var equipped: bool = Save.data[kind[2]] == id
    var card := Ui.button("", 18, Ui.PAPER if equipped else tint.darkened(0.15), _click)
    card.custom_minimum_size = Vector2(172, 206)
    card.clip_contents = true
    card.mouse_filter = Control.MOUSE_FILTER_PASS
    var glow := TextureRect.new()
    var gradient := GradientTexture2D.new()
    var ramp := Gradient.new()
    ramp.set_color(0, tint.lerp(Color(0.25, 0.27, 0.4), 0.25))
    ramp.set_color(1, tint.darkened(0.62))
    gradient.gradient = ramp
    gradient.fill = GradientTexture2D.FILL_RADIAL
    gradient.fill_from = Vector2(0.5, 0.45)
    gradient.fill_to = Vector2(1.0, 0.95)
    glow.texture = gradient
    glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
    glow.offset_bottom = -6
    glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.add_child(glow)
    var art := TextureRect.new()
    art.texture = load("res://assets/images/%s_%s.png" % [kind[2], id])
    art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    art.offset_bottom = -46
    art.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.add_child(art)
    var strip := ColorRect.new()
    strip.color = Color(0.07, 0.075, 0.13, 0.9)
    strip.anchor_right = 1.0
    strip.anchor_top = 1.0
    strip.anchor_bottom = 1.0
    strip.offset_top = -50
    strip.offset_left = 3
    strip.offset_right = -3
    strip.offset_bottom = -6
    strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.add_child(strip)
    var label := Ui.label(info["name"], 18, Color.WHITE, true)
    label.position = Vector2(10, 1)
    strip.add_child(label)
    var state := "ÉQUIPÉ" if equipped else (String(Items.RARITY[info["rarity"]]["name"]) if locker else "%d pièces" % info["price"])
    var sub := Ui.label(state, 14, Ui.YELLOW if equipped or not locker else tint.lightened(0.3))
    sub.position = Vector2(10, 25)
    strip.add_child(sub)
    card.pressed.connect(func() -> void:
        if locker:
            Save.data[kind[2]] = id
            Save.store()
            _open("casier")
        else:
            _offer(id, kind)
        _preview(id, kind))
    return card


func _preview(id: String, kind: Array) -> void:
    _show_glider = kind[2] == "glider"
    if _show_glider:
        hero.glider.build(id)
        hero.glider.open = 0.0
        hero.glider.deploy()
    else:
        hero.set_skin(id)
        _emote = "groove"
        _emote_time = 2.6


func _offer(id: String, kind: Array) -> void:
    for old in _content.find_children("Offre", "PanelContainer", false, false):
        old.name = "Ancienne"
        old.queue_free()
    var info: Dictionary = kind[1][id]
    var price: int = info["price"]
    var panel := PanelContainer.new()
    panel.name = "Offre"
    var style := Ui.box(Ui.INK, 16)
    style.set_content_margin_all(16)
    panel.add_theme_stylebox_override("panel", style)
    _anchor(panel, 0.0, 1.0, Rect2(48, -206, 400, 170))
    _content.add_child(panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 6)
    panel.add_child(column)
    column.add_child(Ui.label(info["name"], 30, Color.WHITE, true))
    column.add_child(Ui.label(info["text"], 16, Ui.MUTED))
    var enough := int(Save.data["coins"]) >= price
    var buy := Ui.button("ACHETER  –  %d" % price if enough else "IL MANQUE %d PIÈCES" % (price - int(Save.data["coins"])), 22, Ui.YELLOW if enough else Color(0.3, 0.31, 0.38), func() -> void:
        if int(Save.data["coins"]) < price or id in Save.data[kind[3]]:
            return
        Save.data["coins"] = int(Save.data["coins"]) - price
        Save.data[kind[3]].append(id)
        Save.data[kind[2]] = id
        Save.store()
        _audio.stream = Sounds.stream("elimination")
        _audio.play()
        _open("boutique")
        _preview(id, kind), Ui.NAVY if enough else Color.WHITE)
    buy.disabled = not enough
    buy.custom_minimum_size.y = 54
    column.add_child(buy)


# --- Défis, carrière, réglages ---

func _goal(id: String) -> int:
    return int(Save.QUESTS[id]["goal"]) * int(Save.data["quests"][id]["step"])


func _quest_card(id: String) -> PanelContainer:
    var goal := _goal(id)
    var count := int(Save.data["quests"][id]["count"])
    var card := PanelContainer.new()
    var style := Ui.box(Ui.INK, 10)
    style.set_content_margin_all(13)
    card.add_theme_stylebox_override("panel", style)
    card.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var column := VBoxContainer.new()
    card.add_child(column)
    var row := HBoxContainer.new()
    column.add_child(row)
    var text := Ui.label(String(Save.QUESTS[id]["text"]) % goal, 17)
    text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(text)
    row.add_child(Ui.label("+%d" % (int(Save.QUESTS[id]["coins"]) * int(Save.data["quests"][id]["step"])), 19, Ui.YELLOW, true))
    column.add_child(_meter(count, goal, 8, Ui.YELLOW))
    column.add_child(Ui.label("%d / %d" % [count, goal], 13, Ui.MUTED))
    return card


func _tab_defis() -> void:
    var column := _panel("DÉFIS")
    column.add_child(Ui.label("Chaque défi réussi revient plus dur, avec plus de pièces.", 16, Ui.MUTED))
    var list := _scroll(column)
    for id: String in Save.QUESTS:
        list.add_child(_quest_card(id))


func _tab_carriere() -> void:
    var column := _panel("CARRIÈRE")
    var data := Save.data
    var xp := int(data["xp"]) % 500
    column.add_child(Ui.label("Niveau %d   –   %d / 500 XP" % [Save.level(), xp], 22, Ui.CYAN))
    column.add_child(_meter(xp, 500, 12, Ui.YELLOW))
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 12)
    grid.add_theme_constant_override("v_separation", 12)
    column.add_child(grid)
    var games := maxi(1, int(data["games"]))
    for stat: Array in [["Parties jouées", str(int(data["games"]))], ["Victoires", str(int(data["wins"]))], ["Éliminations", str(int(data["elims"]))], ["Record en une partie", str(int(data["best"]))], ["Taux de victoire", "%d %%" % (100 * int(data["wins"]) / games)], ["Moyenne d'élims", "%.1f" % (float(data["elims"]) / games)]]:
        var card := PanelContainer.new()
        var style := Ui.box(Ui.TILE, 10)
        style.set_content_margin_all(14)
        card.add_theme_stylebox_override("panel", style)
        card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        var cell := VBoxContainer.new()
        card.add_child(cell)
        cell.add_child(Ui.label(stat[1], 38, Color.WHITE, true))
        cell.add_child(Ui.label(stat[0], 16, Ui.MUTED))
        grid.add_child(card)


func _switch(row: HBoxContainer, text: String, on: bool, action: Callable) -> void:
    var button := Ui.button(text, 18, Ui.YELLOW if on else Ui.TILE, func() -> void:
        _click()
        action.call()
        _open("reglages"), Ui.NAVY if on else Color.WHITE)
    button.custom_minimum_size = Vector2(230, 54)
    row.add_child(button)


func _tab_reglages() -> void:
    var column := _scroll(_panel("RÉGLAGES"))
    column.add_theme_constant_override("separation", 16)
    _slider(column, "Sensibilité de la vue", "sens", 0.3, 2.5)
    _slider(column, "Volume", "volume", 0.0, 1.0)
    column.add_child(Ui.label("Qualité graphique", 19))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    column.add_child(row)
    var names := ["AUTO", "FLUIDE", "BELLE"]
    for i in 3:
        var on := int(Save.data["quality"]) == i
        var button := Ui.button(names[i], 20, Ui.YELLOW if on else Ui.TILE, func() -> void:
            _click()
            Save.data["quality"] = i
            Fluidite.forget()
            _open("reglages"), Ui.NAVY if on else Color.WHITE)
        button.custom_minimum_size = Vector2(150, 54)
        row.add_child(button)
    column.add_child(_note("« Fluide » est conseillé sur téléphone. Le jeu règle ensuite tout seul la netteté pour rester fluide.", 15, Ui.MUTED))
    var more := HBoxContainer.new()
    more.add_theme_constant_override("separation", 10)
    column.add_child(more)
    _switch(more, "IMAGES PAR SECONDE", bool(Save.data["images"]), func() -> void: Save.data["images"] = not Save.data["images"])
    if Ecran.desktop():
        _switch(more, "PLEIN ÉCRAN (%s)" % Ecran.shortcut().to_upper(), Ecran.is_full(), Ecran.toggle)
    var state := "Version " + MiseAJour.current()
    if MiseAJour.latest != "":
        state += ". La %s est disponible sur le site." % MiseAJour.latest if MiseAJour.available() else ", c'est la dernière."
    else:
        state += "."
    column.add_child(_note(state + " Sans connexion, tous les modes marchent contre l'ordinateur.", 15, Ui.MUTED))
    column.add_child(Ui.label("Commandes clavier", 22, Ui.PAPER, true))
    var keys := GridContainer.new()
    keys.columns = 4
    keys.add_theme_constant_override("h_separation", 12)
    keys.add_theme_constant_override("v_separation", 8)
    column.add_child(keys)
    for pair: Array in [["ZQSD", "Bouger"], ["Maj", "Sprinter"], ["Espace", "Sauter, planer, piquer"], ["Clics", "Tirer et viser"], ["A", "Grappin"], ["G", "Dash"], ["F", "Onde de choc"], ["T", "Relique"], ["C", "Pont"], ["V", "Rempart"], ["X", "Pilier de lumière"], ["E", "Ouvrir, ramasser"], ["R", "Recharger"], ["M", "Carte"], ["1 à 5", "Choisir un objet"], ["Échap", "Libérer la souris"], [Ecran.shortcut(), "Plein écran"]]:
        var cap := PanelContainer.new()
        var style := Ui.box(Ui.TILE, 7)
        style.border_color = Ui.TILE.darkened(0.35)
        style.border_width_bottom = 3
        style.content_margin_left = 10
        style.content_margin_right = 10
        cap.add_theme_stylebox_override("panel", style)
        var name := Ui.label(pair[0], 16, Ui.PAPER, true)
        name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        cap.add_child(name)
        cap.custom_minimum_size.x = 72
        keys.add_child(cap)
        var use := Ui.label(pair[1], 16, Ui.MUTED)
        use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        keys.add_child(use)
    column.add_child(_note("Au tactile : pousse le stick au-delà du cercle, vers le haut, pour sprinter.", 15, Ui.MUTED))


# --- Reliques et contrées ---

func _tab_reliques() -> void:
    var column := _panel("RELIQUES CÉLESTES")
    column.add_child(_note("Une seule à la fois, portée sur toi. On les trouve dans les sanctuaires, sous une colonne de lumière, et parfois dans les coffres.", 16, Ui.MUTED))
    var list := _scroll(column)
    for id: String in Reliques.ORDER:
        var info: Dictionary = Reliques.LIST[id]
        var card := PanelContainer.new()
        var style := Ui.box(Ui.TILE, 14)
        style.border_color = info["color"]
        style.border_width_left = 5
        style.set_content_margin_all(8)
        card.add_theme_stylebox_override("panel", style)
        card.mouse_filter = Control.MOUSE_FILTER_PASS
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 14)
        card.add_child(row)
        var art := TextureRect.new()
        art.texture = load("res://assets/images/icone_%s.png" % id)
        art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        art.custom_minimum_size = Vector2(76, 76)
        art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        row.add_child(art)
        var words := VBoxContainer.new()
        words.alignment = BoxContainer.ALIGNMENT_CENTER
        words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        words.add_theme_constant_override("separation", 0)
        row.add_child(words)
        words.add_child(Ui.label(info["name"], 22, (info["color"] as Color).lightened(0.3), true))
        words.add_child(_note(info["text"], 16, Ui.PAPER))
        row.add_child(Ui.label("%d s" % info["wait"], 17, Ui.MUTED))
        list.add_child(card)
    list.add_child(Ui.label("Les contrées", 24, Ui.PAPER, true))
    for q: Array in [["Prairies", "prairie"], ["Forges et volcan", "braise"], ["Mer de Glace", "givre"], ["Canyon des Vents", "sable"], ["Marais Lumineux", "marais"], ["Bois Brumeux", "brume"], ["Néo-Cité", "neon"], ["Plaine d'Orage", "orage"], ["Jardins Suspendus", "vide"], ["Lac Miroir", "lagon"], ["Ossuaire des Géantes", "os"], ["Ruines", "ruines"], ["Observatoire", "nuit"]]:
        var line := HBoxContainer.new()
        line.add_theme_constant_override("separation", 12)
        var dot := ColorRect.new()
        dot.color = (Biomes.LIST[q[1]]["bas"] as Color).lerp(Biomes.LIST[q[1]]["sol"][0], 0.4)
        dot.custom_minimum_size = Vector2(8, 24)
        line.add_child(dot)
        var name := Ui.label(q[0], 17, Ui.PAPER, true)
        name.custom_minimum_size.x = 200
        line.add_child(name)
        var rule := _note(Biomes.LIST[q[1]]["regle"], 15, Ui.MUTED)
        rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        line.add_child(rule)
        list.add_child(line)


func _slider(column: VBoxContainer, text: String, key: String, low: float, high: float) -> void:
    var label := Ui.label("", 19)
    var slider := HSlider.new()
    slider.min_value = low
    slider.max_value = high
    slider.step = 0.05
    slider.value = Save.data[key]
    slider.custom_minimum_size.y = 36
    var refresh := func(value: float) -> void:
        Save.data[key] = value
        label.text = "%s : %d %%" % [text, roundi(value * 100.0)]
        Save.apply_volume()
    refresh.call(slider.value)
    slider.value_changed.connect(refresh)
    column.add_child(label)
    column.add_child(slider)
