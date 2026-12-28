extends SceneTree
# Fabrique les images de l'interface à partir des modèles 3D du jeu.
# Lancer : godot --path . --resolution 1920x1080 -s outils/images.gd

const Island := preload("res://scripts/island.gd")
const SkyMaker := preload("res://scripts/sky.gd")
const Character := preload("res://scripts/character.gd")
const Skins := preload("res://scripts/skins.gd")
const Whale := preload("res://scripts/baleine.gd")
const Gliders := preload("res://scripts/gliders.gd")
const Items := preload("res://scripts/items.gd")
const Reliques := preload("res://scripts/reliques.gd")
const OUT := "res://assets/images/"


func _initialize() -> void:
    _run()


func _studio(size: Vector2i) -> SubViewport:
    var view := SubViewport.new()
    view.size = size
    view.transparent_bg = true
    view.own_world_3d = true
    view.msaa_3d = Viewport.MSAA_8X
    view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    root.add_child(view)
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0, 0, 0, 0)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.7, 0.8, 1)
    env.ambient_light_energy = 0.6
    world.environment = env
    view.add_child(world)
    for q: Array in [[Vector3(-38, 150, 0), 1.0], [Vector3(-15, -40, 0), 0.6], [Vector3(-30, -100, 0), 0.4]]:
        var sun := DirectionalLight3D.new()
        sun.rotation_degrees = q[0]
        sun.light_energy = q[1]
        view.add_child(sun)
    return view


func _shot(view: Viewport, file: String, size := Vector2i.ZERO) -> void:
    for i in 3:
        await process_frame
    await RenderingServer.frame_post_draw
    var image := view.get_texture().get_image()
    if size != Vector2i.ZERO:
        image.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
    if file.ends_with(".jpg"):
        image.convert(Image.FORMAT_RGB8)
        image.save_jpg(OUT + file, 0.9)
    else:
        image.save_png(OUT + file)


func _run() -> void:
    await process_frame
    var part := OS.get_environment("PARTIE")
    if part != "scenes":
        await _icons()
    if part != "icones":
        await _scenes()
    quit()


func _icons() -> void:
    var view := _studio(Vector2i(512, 512))
    var camera := Camera3D.new()
    view.add_child(camera)
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    var zoom := {"pistolet": 0.36, "pompe": 0.82, "assaut": 0.8, "sniper": 1.12, "kit": 0.48, "mini": 0.32, "gros": 0.46}
    var middle := {"pistolet": Vector3(0, 0, -0.05), "pompe": Vector3(0, 0.03, -0.14), "assaut": Vector3(0, 0.03, -0.14), "sniper": Vector3(0, 0.06, -0.31)}
    for id: String in zoom:
        var item := Items.weapon(id, 1) if Items.WEAPONS.has(id) else Items.heal(id)
        var holder := Node3D.new()
        view.add_child(holder)
        for mesh: ArrayMesh in Items.mesh_of(item):
            var node := MeshInstance3D.new()
            node.mesh = mesh
            node.position = -(middle.get(id, Vector3.ZERO) as Vector3)
            holder.add_child(node)
        camera.size = zoom[id]
        var weapon: bool = item["type"] == "arme"
        holder.rotation.x = 0.55 if weapon else 0.0
        camera.look_at_from_position(Vector3(-3, 0.5, -0.7) if weapon else Vector3(-1.0, 0.6, -3), Vector3.ZERO)
        await _shot(view, "icone_%s.png" % id, Vector2i(160, 160))
        holder.free()
    for id: String in Reliques.ORDER:
        var node := MeshInstance3D.new()
        node.mesh = Reliques.mesh_of(id)
        view.add_child(node)
        var box := node.mesh.get_aabb()
        node.position = -box.get_center()
        camera.size = maxf(box.size.y, maxf(box.size.x, box.size.z) * 0.9) * 1.12
        camera.look_at_from_position(Vector3(-3, 0.5, -0.9) if id == "egide" else (Vector3(-1.0, 1.9, -2.4) if id == "etoile" else Vector3(-0.8, 0.6, -3)), Vector3.ZERO)
        await _shot(view, "icone_%s.png" % id, Vector2i(160, 160))
        node.free()
    camera.projection = Camera3D.PROJECTION_PERSPECTIVE
    camera.fov = 24
    for id: String in Skins.LIST:
        var body := Character.new()
        view.add_child(body)
        body.set_skin(id)
        body.emote = "pose"
        body.rotation.y = 0.3
        for i in 40:
            body.update(0.03)
        camera.look_at_from_position(Vector3(0, 1.5, -3.3), Vector3(0, 1.36, 0))
        await _shot(view, "skin_%s.png" % id, Vector2i(256, 256))
        body.free()
    for id: String in Gliders.LIST:
        var glider := Gliders.new()
        view.add_child(glider)
        glider.build(id)
        glider.deploy()
        for i in 40:
            glider.update(0.04)
        camera.fov = 30
        var y := 0.85 if id == "toile" else 0.45
        camera.look_at_from_position(Vector3(2.6, y + 3.4, -5.6), Vector3(0, y, 0))
        await _shot(view, "glider_%s.png" % id, Vector2i(256, 256))
        glider.free()
    view.free()


func _pose(world: Node3D, skin: String, at: Vector3, turn: float, weapon: String, rarity := 2) -> Character:
    var body := Character.new()
    world.add_child(body)
    body.set_skin(skin)
    body.hold(Items.weapon(weapon, rarity))
    body.position = at
    body.rotation.y = turn
    return body


func _scenes() -> void:
    var world := Node3D.new()
    root.add_child(world)
    root.msaa_3d = Viewport.MSAA_4X
    SkyMaker.setup(world, true)
    var clouds := Node3D.new()
    world.add_child(clouds)
    SkyMaker.clouds(clouds, 290.0, 430, -80, 30, 40)
    var island := Island.new()
    world.add_child(island)
    island.build()
    var camera := Camera3D.new()
    world.add_child(camera)
    camera.far = 1200
    camera.fov = 48
    camera.make_current()
    var whale := Whale.new()
    world.add_child(whale)
    whale.setup(-0.5, 0.0, null)
    whale.set_process(false)
    whale.global_transform = Transform3D(Basis(Vector3.UP, 5.6), Vector3(30, 86, 128))
    camera.look_at_from_position(Vector3(150, 78, 236), Vector3(2, 24, -10))
    await _shot(root, "lobby.jpg")
    # Vignettes des modes
    var small := Vector2i(960, 540)
    camera.fov = 42
    whale.global_transform = Transform3D(Basis(Vector3.UP, 4.4), Vector3(-52, 88, 100))
    camera.look_at_from_position(Vector3(-190, 112, 236), Vector3(8, 8, 0))
    await _shot(root, "mode_royale.jpg", small)
    whale.visible = false
    var casts := {"duo": ["nova", "kael"], "trio": ["volta", "aurora", "kage"], "cinq": ["corail", "vortex", "solaris", "nova", "kage"]}
    var places := {"duo": [Island.ARENA, 0.5, 9.6], "trio": [Island.PLACES["Val Fleuri"][0] + Vector2(4, 4), 2.4, 3.0], "cinq": [Island.CENTER, 0.5, 15.5]}
    var guns := ["assaut", "pompe", "sniper", "assaut", "pompe"]
    for id: String in casts:
        var bodies := []
        var center: Vector2 = places[id][0]
        var turn: float = places[id][1]
        var count: int = casts[id].size()
        var facing := Basis(Vector3.UP, turn)
        var back := facing * Vector3(0, 0, -places[id][2])
        center += Vector2(back.x, back.z)
        for i in count:
            var offset := facing * Vector3((i - (count - 1) / 2.0) * 1.0, 0, absf(i - (count - 1) / 2.0) * 0.45)
            var p := center + Vector2(offset.x, offset.z)
            bodies.append(_pose(world, casts[id][i], Vector3(p.x, island.ground(p.x, p.y) + (0.1 if id == "trio" else 0.0), p.y), turn + (i - (count - 1) / 2.0) * -0.18, guns[i], i % 4))
        for k in 40:
            for body: Character in bodies:
                body.update(0.03)
        var y := island.ground(center.x, center.y)
        var from := facing * Vector3(-0.8, 0.85, -4.2 - count * 0.45)
        camera.look_at_from_position(Vector3(center.x, y, center.y) + from, Vector3(center.x, y + 1.25, center.y) + facing * Vector3(0.9, 0, 0))
        await _shot(root, "mode_%s.jpg" % id, small)
        for body: Character in bodies:
            body.free()
    # Carte vue du dessus : toute l'île, avec ses noms posés par le jeu
    clouds.visible = false
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = Island.MAP_SIZE
    camera.near = 240.0   # les nuages passent au-dessus de la coupe
    camera.look_at_from_position(Vector3(0, 300, 0), Vector3.ZERO, Vector3.FORWARD)
    for i in 3:
        await process_frame
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    var side := image.get_height()
    image = image.get_region(Rect2i((image.get_width() - side) / 2, 0, side, side))
    image.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
    image.convert(Image.FORMAT_RGB8)
    image.save_jpg(OUT + "carte.jpg", 0.9)
