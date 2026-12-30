extends Node3D
# Une partie : Battle Royale ou manches par équipes, seul avec des bots ou en ligne.
# En ligne, l'hôte décide des bots, du butin, de la zone et de l'ordre des éliminations ;
# chaque appareil commande son propre joueur et subit lui-même les dégâts qu'il reçoit.

const Kit := preload("res://scripts/kit.gd")
const Items := preload("res://scripts/items.gd")
const Sounds := preload("res://scripts/sounds.gd")
const SkyMaker := preload("res://scripts/sky.gd")
const Island := preload("res://scripts/island.gd")
const Player := preload("res://scripts/player.gd")
const Bot := preload("res://scripts/bot.gd")
const Hud := preload("res://scripts/hud.gd")
const Save := preload("res://scripts/save.gd")
const Skins := preload("res://scripts/skins.gd")
const Gliders := preload("res://scripts/gliders.gd")
const Net := preload("res://scripts/reseau.gd")
const Fluidite := preload("res://scripts/fluidite.gd")
const Reflet := preload("res://scripts/reflet.gd")
const Baleine := preload("res://scripts/baleine.gd")
const Piece := preload("res://scripts/piece.gd")
const Biomes := preload("res://scripts/biomes.gd")
const Coffre := preload("res://scripts/coffre.gd")
const Reliques := preload("res://scripts/reliques.gd")
const Climat := preload("res://scripts/climat.gd")
const Singularite := preload("res://scripts/singularite.gd")
const CASE := 30.0            # côté des cases où sont rangés les coffres

const ROYALE_SIZE := 24
const ROUNDS := 3
const MAX_PIECES := 70
# [attente, durée du rétrécissement, rayon final, dégâts par seconde]
const START_RADIUS := 372.0
const ROYALE_ZONE := [[95.0, 55.0, 215.0, 1.0], [48.0, 44.0, 128.0, 2.0], [38.0, 36.0, 68.0, 4.0], [28.0, 28.0, 26.0, 7.0], [16.0, 24.0, 0.0, 10.0]]
const TEAM_ZONE := [[55.0, 40.0, 13.0, 3.0], [20.0, 18.0, 0.0, 7.0]]
const NAMES := ["Orion", "Zéphyr", "Blaze", "Kira", "Luna", "Titan", "Écho", "Raven", "Pixel", "Atlas", "Comète", "Shadow", "Neko", "Drako", "Sasha", "Milo", "Yuna", "Rex", "Iris", "Django", "Nox", "Tara", "Loki", "Zola", "Enzo", "Maya"]

var mode := {}
var royale := true
var island: Island
var player: Player
var hud: Hud
var fighters: Array[Node3D] = []
var loots: Array[Dictionary] = []
var _chest_grid := {}
var _turning: Array[Node3D] = []   # butin assez proche pour tourner sur lui-même
var chests: Array[Dictionary] = []
var finished := false
var elapsed := 0.0
var pause := 0.0
var score := [0, 0]
var round_index := 0

var zone_center := Vector2.ZERO
var zone_radius := START_RADIUS
var next_center := Vector2.ZERO
var next_radius := 215.0
var zone_wait := 95.0
var shrinking := false
var phase := 0
var whale: Baleine
var climat: Climat
var pieces := {}
var net: Net                  # null hors ligne
var host := true              # cet appareil commande les bots et arbitre
var waiting := false          # en ligne : les autres chargent encore

var _phases := ROYALE_ZONE
var _from_center := Vector2.ZERO
var _from_radius := START_RADIUS
var _zone_mesh := MeshInstance3D.new()
var _zone_tick := 0.0
var _round_over := false
var _ui_audio := AudioStreamPlayer.new()
var _chest_meshes: Array = []
var _tick := 0
var _place := ""
var _burst_mesh := SphereMesh.new()
var _rng := RandomNumberGenerator.new()
var _online := false
var _ready_peers := {}
var _wait_time := 0.0
var _loot_id := 0
var _piece_id := 0
var _done := false
var _last_packet := {}
var _near_crystal := false
var _hum := AudioStreamPlayer3D.new()
var _speakers: Array[AudioStreamPlayer3D] = []
var _voice := 0
var _step := 0
var _step_players: Array[AudioStreamPlayer3D] = []
var _crater: ArrayMesh
var light := false            # qualité fluide
var fluid := Fluidite.new()
var _send_wait := 0.0
var _look_wait := 0.0
var _flashes: Array[ArrayMesh] = []
var _tracers := {}
var _dusts := {}
var _wave_mesh: SphereMesh


func _ready() -> void:
    randomize()
    Save.load_data()
    net = Net.current if Net.current and Net.current.state == "partie" else null
    _online = net != null
    host = net == null or net.hosting
    mode = net.mode() if net else Save.mode()
    _rng.seed = int(net.launch["graine"]) if net else randi()
    royale = mode["id"] == "royale"
    var high := Save.high()
    light = not high
    var parts := SkyMaker.setup(self, high)
    add_child(fluid)
    fluid.setup(parts)
    SkyMaker.clouds(self, 395.0, 720.0, -80.0, 55.0, 52, high)
    _ui_audio.max_polyphony = 5
    add_child(_ui_audio)
    _burst_mesh.radius = 0.06
    _burst_mesh.height = 0.12
    _burst_mesh.radial_segments = 6
    _burst_mesh.rings = 3
    island = Island.new()
    add_child(island)
    island.build(not high)
    climat = Climat.new()
    add_child(climat)
    _make_zone()
    for i in 6:
        var speaker := AudioStreamPlayer3D.new()
        speaker.unit_size = 11.0
        speaker.max_distance = 80.0
        add_child(speaker)
        _speakers.append(speaker)
    for i in 4:
        var speaker := AudioStreamPlayer3D.new()
        speaker.unit_size = 5.0
        speaker.max_distance = 22.0
        add_child(speaker)
        _step_players.append(speaker)
    _hum.stream = Sounds.loop("coffre_appel")
    _hum.unit_size = 4.0
    _hum.max_distance = 17.0
    add_child(_hum)
    if royale:
        whale = Baleine.new()
        add_child(whale)
        whale.setup(_rng.randf() * TAU, _rng.randf_range(-55.0, 55.0), Sounds.stream("baleine"))
    _spawn_fighters()
    climat.setup(self, parts)
    var layer := CanvasLayer.new()
    add_child(layer)
    hud = Hud.new()
    hud.game = self
    player.hud = hud
    layer.add_child(hud)
    if royale:
        _board_whale()
    _warm()
    if net:
        net.received.connect(_on_message)
        net.snapshot.connect(_on_snapshot)
        net.left.connect(_on_left)
        waiting = true
        if not royale:
            for fighter in fighters:
                fighter.set_physics_process(false)
                fighter.global_position = Vector3(0, 36, 0)
        hud.banner("EN LIGNE", "En attente des autres joueurs…")
        if not host:
            net.send({"t": "pret"})
        net.flush()
    else:
        _launch()


# Montre chaque effet une première fois, minuscule, pendant le chargement :
# la carte graphique les prépare tous d'un coup, au lieu de saccader en plein combat.
func _warm() -> void:
    var stage := Node3D.new()
    player.camera.add_child(stage)
    stage.position = Vector3(0, 0, -4)
    stage.scale = Vector3.ONE * 0.002
    var ghost := MeshInstance3D.new()
    ghost.mesh = _burst_mesh
    ghost.material_override = glass(Color.WHITE, 0.5)
    stage.add_child(ghost)
    for kind: String in Piece.KINDS:
        var piece := Piece.new()
        piece.setup(self, "", kind, Color.WHITE, Piece.PILLAR)
        piece.collision_layer = 0
        piece.process_mode = Node.PROCESS_MODE_DISABLED
        stage.add_child(piece)
    var star := Singularite.new()
    star.setup(self, player)
    star.process_mode = Node.PROCESS_MODE_DISABLED
    stage.add_child(star)
    stage.add_child(Coffre.new())
    for item: Dictionary in [Items.weapon("assaut"), Items.weapon("pompe"), Items.weapon("sniper"), Items.heal("mini"), Items.heal("gros"), Items.heal("kit")]:
        for mesh: Mesh in Items.mesh_of(item):
            var part := MeshInstance3D.new()
            part.mesh = mesh
            stage.add_child(part)
    for id: String in Reliques.ORDER:
        var column := MeshInstance3D.new()
        column.mesh = _beam(id)
        stage.add_child(column)
    if _flashes.is_empty():
        for k in 4:
            _flashes.append(_flash_mesh())
    show_burst(camera_position() - player.camera.global_basis.z * 5.0, Color(1, 1, 1), 2, 0.1)
    climat.warm()
    get_tree().create_timer(0.4).timeout.connect(stage.queue_free)
    # Les sons aussi, pour ne pas lire un fichier au premier tir
    for id: String in ["coffre", "tir_pistolet", "tir_assaut", "tir_pompe", "tir_sniper", "grappin", "dash", "onde", "forge", "butin", "elimination", "saut", "planeur", "tremplin", "pas_0", "pas_1", "pas_2"]:
        Sounds.stream(id)


# Tout le monde est prêt : la partie commence.
func _launch() -> void:
    waiting = false
    if host and net:
        net.send({"t": "go"})
    if royale:
        hud.banner("BALEINE CÉLESTE", "Choisis ton endroit, puis saute")
        if host:
            _plan_zone()
    elif host:
        _start_round()


func camera_position() -> Vector3:
    return player.camera.global_position


# Temps entre deux pas d'un bot : court près d'un joueur (même en ligne), plus long au loin.
func period(at: Vector3) -> float:
    var near := camera_position().distance_to(at)
    if net:
        for fighter in fighters:
            if fighter is Reflet:
                near = minf(near, fighter.global_position.distance_to(at))
    if light:
        return 0.0 if near < 45.0 else 1.0 / 15.0
    return 0.0 if near < 90.0 else 1.0 / 30.0


# Temps entre deux poses d'un personnage : ce qui est loin ou hors champ bouge moins souvent.
func rhythm(fighter: Node3D, far: float) -> float:
    if fighter == player:
        return 0.0
    if far > 5.0 and not player.camera.is_position_in_frustum(fighter.chest()):
        return 0.066 if far < 30.0 else (0.5 if light else 0.2)
    if light:
        return 0.0 if far < 16.0 else (0.033 if far < 45.0 else (0.066 if far < 90.0 else 0.2))
    return 0.0 if far < 45.0 else (0.05 if far < 90.0 else 0.1)


# ---------- Mise en place ----------

# La liste est tirée avec la même graine partout : tous les appareils ont la même.
func _spawn_fighters() -> void:
    var names := NAMES.duplicate()
    for i in range(names.size() - 1, 0, -1):
        var k := _rng.randi_range(0, i)
        var old: String = names[i]
        names[i] = names[k]
        names[k] = old
    var skins := Skins.LIST.keys()
    var gliders := Gliders.LIST.keys()
    var size: int = mode["team"]
    var humans: Array = net.launch["liste"] if net else [{"id": 1, "nom": "Toi", "skin": Save.data["skin"], "glider": Save.data["glider"]}]
    var together: bool = net != null and bool(net.launch["ensemble"])
    var rows := []
    var filled := [0, 0]
    for i in humans.size():
        var side := i
        if royale:
            side = 0 if together else i
        elif together:
            side = 0
        else:
            side = i % 2
        if not royale:
            filled[side] += 1
        rows.append([humans[i], side])
    var total := ROYALE_SIZE if royale else size * 2
    for i in range(rows.size(), total):
        var side := i
        if not royale:
            side = 0 if filled[0] < size else 1
            filled[side] += 1
        rows.append([{"id": 0, "nom": names[i % names.size()], "skin": skins[_rng.randi() % skins.size()], "glider": gliders[_rng.randi() % gliders.size()]}, side])
    var my_id: int = net.my_id if net else 1
    for i in rows.size():
        var info: Dictionary = rows[i][0]
        var id := int(info["id"])
        var fighter: Node3D
        if id == my_id:
            player = Player.new()
            fighter = player
        elif id == 0 and host:
            fighter = Bot.new()
        else:
            fighter = Reflet.new()
        fighter.index = i
        fighter.owner_id = id if id > 0 else 1
        var skin: String = info["skin"] if Skins.LIST.has(info["skin"]) else "nova"
        var glider: String = info["glider"] if Gliders.LIST.has(info["glider"]) else "delta"
        fighter.setup(self, str(info["nom"]) if id != my_id or net else "Toi", skin, glider, rows[i][1])
        fighter.died.connect(_on_died)
        fighters.append(fighter)
        add_child(fighter)


func _board_whale() -> void:
    for xf in island.chests:
        _add_chest(xf)
    for spot in island.loot_spots:
        _add_loot(spot, _random_item(), _loot_id)
        _loot_id += 1
    # Une relique par sanctuaire, dans un ordre différent à chaque partie
    var first := _rng.randi() % Reliques.ORDER.size()
    for k in island.relic_spots.size():
        _add_loot(island.relic_spots[k], Reliques.item(Reliques.ORDER[(first + k) % Reliques.ORDER.size()]), _loot_id)
        _loot_id += 1
    var turn := whale.rotation.y
    for i in fighters.size():
        var fighter := fighters[i]
        var seat := Vector2((i % 3 - 1) * 2.1, -11.5 + (i / 3) * 3.3)
        fighter.shield = 50.0
        fighter.board(seat)
        fighter.rotation.y = turn
        fighter.global_position = whale.global_transform * Vector3(seat.x, whale.DECK_Y, seat.y)
        if fighter == player:
            player.yaw = turn
            player.pitch = -0.3
        elif not fighter.simulated:
            fighter.put(fighter.global_position, turn)
        else:
            var place: Array = island.PLACES.values().pick_random()
            var spot: Vector2 = place[0] + Vector2.from_angle(randf() * TAU) * randf() * place[1] * 0.8
            fighter.land_at(Vector3(spot.x, 0, spot.y))


func _start_round() -> void:
    for loot in loots:
        loot["node"].queue_free()
    loots.clear()
    for id: String in pieces.keys():
        pieces[id].queue_free()
    pieces.clear()
    var place: Array = island.PLACES.values().pick_random()
    var axis := Vector2.from_angle(randf() * TAU)
    var spots: Array[Vector3] = []
    var ranks := [0, 0]
    for fighter in fighters:
        var side := 1.0 if fighter.team == 0 else -1.0
        var rank: int = ranks[fighter.team]
        ranks[fighter.team] += 1
        spots.append(_free_spot(place[0] + axis * side * 27.0 + axis.orthogonal() * (rank - (int(mode["team"]) - 1) / 2.0) * 3.0))
    var data := {"t": "manche", "n": round_index + 1, "ou": place[0], "axe": axis, "places": spots, "score": score, "reliques": fighters.map(func(_f: Node3D) -> String: return Reliques.ORDER.pick_random())}
    tell(data)
    _apply_round(data)
    _plan_zone()


func _apply_round(data: Dictionary) -> void:
    waiting = false
    round_index = int(data["n"])
    score = data["score"]
    _round_over = false
    _phases = TEAM_ZONE
    for loot in loots:
        loot["node"].queue_free()
    loots.clear()
    for id: String in pieces.keys():
        pieces[id].queue_free()
    pieces.clear()
    zone_center = data["ou"]
    zone_radius = 46.0
    phase = 0
    var axis: Vector2 = data["axe"]
    for i in fighters.size():
        var fighter := fighters[i]
        fighter.reset()
        fighter.shield = 50.0
        fighter.slots = [Items.weapon("assaut", 1), Items.weapon("pompe", 1), Items.weapon("sniper", 1), Items.heal("mini", 3), Items.heal("kit", 1)] as Array[Dictionary]
        fighter.slot = -1
        fighter.select(0)
        fighter.relic = Reliques.item(data["reliques"][i])
        var side := 1.0 if fighter.team == 0 else -1.0
        var spot: Vector3 = data["places"][i]
        fighter.global_position = spot
        fighter.frozen = true
        fighter.rotation.y = atan2(axis.x * side, axis.y * side)
        if fighter == player:
            player.yaw = fighter.rotation.y
            player.pitch = -0.12
            player.focus = player
        elif fighter.simulated:
            fighter.goal = Vector3(zone_center.x, 0, zone_center.y)
        else:
            fighter.put(spot, fighter.rotation.y)
    pause = 3.6
    hud.banner("MANCHE %d" % round_index, "Ton équipe %d  –  %d Adversaires" % [score[player.team], score[1 - player.team]])


# Point dégagé au sol le plus proche de l'endroit voulu.
func _free_spot(p: Vector2) -> Vector3:
    var space := get_world_3d().direct_space_state
    for i in 40:
        var q := (p + Vector2.from_angle(i * 2.4) * sqrt(i) * 1.6).limit_length(323.0)
        var y := island.ground(q.x, q.y)
        var query := PhysicsRayQueryParameters3D.create(Vector3(q.x, y + 70.0, q.y), Vector3(q.x, y - 3.0, q.y), 1)
        var hit := space.intersect_ray(query)
        if not hit.is_empty() and hit["position"].y < y + 1.2:
            return hit["position"] + Vector3(0, 0.15, 0)
    return Vector3(p.x, island.ground(p.x, p.y) + 1.0, p.y)


# ---------- Butin ----------

func _rarity() -> int:
    var roll := _rng.randf()
    return 3 if roll < 0.06 else (2 if roll < 0.22 else (1 if roll < 0.55 else 0))


func _random_item() -> Dictionary:
    var roll := _rng.randf()
    if roll < 0.62:
        return Items.weapon(["assaut", "assaut", "pompe", "pompe", "sniper"][_rng.randi() % 5], _rarity())
    if roll < 0.8:
        return Items.heal("mini", 2)
    return Items.heal("gros" if roll < 0.9 else "kit")


func _add_loot(pos: Vector3, item: Dictionary, id: int, from := Vector3.INF) -> void:
    var node := Node3D.new()
    node.position = pos
    add_child(node)
    var spin := Node3D.new()
    spin.position.y = 0.75
    spin.rotation = Vector3(0, randf() * TAU, 0.18 if item["type"] == "arme" else 0.0)
    spin.scale = Vector3.ONE * (1.35 if item["type"] == "arme" else 1.5)
    node.add_child(spin)
    for mesh: ArrayMesh in Items.mesh_of(item):
        var part := MeshInstance3D.new()
        part.mesh = mesh
        part.visibility_range_end = 60.0
        part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        spin.add_child(part)
    var halo := MeshInstance3D.new()
    halo.mesh = _halo(item["rarity"])
    if item["type"] == "relique":
        # Une relique se repère de loin : colonne de lumière à sa couleur
        var beam := MeshInstance3D.new()
        beam.mesh = _beam(item["id"])
        beam.visibility_range_end = 170.0
        beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        node.add_child(beam)
        spin.position.y = 1.05
        spin.scale = Vector3.ONE * 2.1
    halo.position.y = 0.05
    halo.visibility_range_end = 60.0
    halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.add_child(halo)
    loots.append({"id": id, "node": node, "spin": spin, "pos": pos, "item": item, "asked": -9.0})
    if from != Vector3.INF:
        # L'objet s'envole du coffre puis retombe en douceur
        halo.visible = false
        var peak := Vector3((from.x + pos.x) / 2.0, maxf(from.y, pos.y) + 1.9, (from.z + pos.z) / 2.0)
        node.position = from
        node.scale = Vector3.ONE * 0.2
        var tween := node.create_tween()
        tween.tween_method(func(t: float) -> void:
            node.position = from.lerp(peak, t).lerp(peak.lerp(pos, t), t)
            node.scale = Vector3.ONE * minf(1.0, 0.2 + t * 1.6), 0.0, 1.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        tween.tween_callback(func() -> void: halo.visible = true)


var _halos := {}
func _halo(rarity: int) -> Mesh:
    if not _halos.has(rarity):
        var kit := Kit.new()
        var color: Color = Items.RARITY[rarity]["color"]
        kit.lathe(Vector3.ZERO, Vector3.UP, [[0, 0.5], [0.03, 0.48], [0.03, 0.38], [0.0, 0.36]], color, 22, Kit.GLOW)
        _halos[rarity] = kit.commit()
    return _halos[rarity]


func _beam(id: String) -> Mesh:
    var key := "beam_" + id
    if not _halos.has(key):
        var mesh := CylinderMesh.new()
        mesh.top_radius = 0.16
        mesh.bottom_radius = 0.42
        mesh.height = 16.0
        mesh.radial_segments = 16
        mesh.rings = 1
        mesh.cap_top = false
        mesh.cap_bottom = false
        var shader := Shader.new()
        shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform vec3 tint : source_color;
void fragment() {
    float side = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
    float rise = 0.75 + 0.25 * sin(UV.y * 60.0 + TIME * 5.0);
    ALBEDO = mix(tint, vec3(1.0), 0.25);
    ALPHA = side * rise * 0.55 * smoothstep(0.0, 0.5, UV.y);
}
"""
        var mat := ShaderMaterial.new()
        mat.shader = shader
        mat.set_shader_parameter("tint", Reliques.LIST[id]["color"])
        mesh.material = mat
        var moved := ArrayMesh.new()
        var arrays := mesh.get_mesh_arrays()
        var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        for k in points.size():
            points[k].y += 8.0
        arrays[Mesh.ARRAY_VERTEX] = points
        moved.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        moved.surface_set_material(0, mat)
        _halos[key] = moved
    return _halos[key]


func _add_chest(xf: Transform3D) -> void:
    var node := Coffre.new()
    node.transform = xf
    add_child(node)
    # Rangé aussi dans les cases voisines : une seule case suffit pour tout trouver à 30 m
    var cell := Vector2i(floori(xf.origin.x / CASE), floori(xf.origin.z / CASE))
    for x in [-1, 0, 1]:
        for y in [-1, 0, 1]:
            _chest_grid.get_or_add(cell + Vector2i(x, y), []).append(chests.size())
    chests.append({"node": node, "pos": xf.origin, "open": false, "asked": -9.0})


# Fait apparaître du butin chez tout le monde (hôte seulement).
func spawn_loot(list: Array, from := Vector3.INF) -> void:
    var sent := []
    for row: Array in list:
        sent.append([_loot_id, row[0], row[1]])
        _add_loot(row[0], row[1], _loot_id, from)
        _loot_id += 1
    tell({"t": "butin", "l": sent, "de": from})


func _chests_near(pos: Vector3) -> Array:
    return _chest_grid.get(Vector2i(floori(pos.x / CASE), floori(pos.z / CASE)), [])


func open_chest(which: int, fighter: Node3D) -> void:
    var chest := chests[which]
    if chest["open"]:
        return
    if not host:
        if elapsed - chest["asked"] > 1.0:
            chest["asked"] = elapsed
            net.send({"t": "ouvrir", "c": which})
        return
    tell({"t": "coffre", "c": which, "i": fighter.index})
    _opened(which, fighter)
    var items := [Items.weapon(["assaut", "pompe", "sniper"].pick_random(), mini(3, _rarity() + int(randf() < 0.35))), Items.heal(["mini", "gros", "kit"].pick_random()), _random_item()]
    if randf() < 0.16:
        items[2] = Reliques.item(Reliques.ORDER.pick_random())
    var node: Node3D = chest["node"]
    var list := []
    for i in 3:
        var out := node.global_basis * Vector3((i - 1) * 1.15, 0, 1.45 - absf(i - 1) * 0.2)
        # Reste devant un mur au lieu de le traverser
        var from := node.global_position + Vector3(0, 0.6, 0)
        var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + out * 1.2, 1))
        if not hit.is_empty():
            out *= 0.45
        list.append([node.global_position + out, items[i]])
    # Le butin sort quand le couvercle s'ouvre
    get_tree().create_timer(Coffre.DELAY).timeout.connect(func() -> void: spawn_loot(list, node.global_position + Vector3(0, 0.9, 0)))


func _opened(which: int, fighter: Node3D) -> void:
    var chest := chests[which]
    if chest["open"]:
        return
    chest["open"] = true
    chest["node"].open(self)
    sound_at("coffre", chest["pos"] + Vector3(0, 0.7, 0))
    if fighter.simulated:
        fighter.energy = minf(100.0, fighter.energy + 40.0)
    if fighter == player:
        _notify(Save.progress("coffres"))


func _notify(text: String) -> void:
    if text != "":
        hud.toast(text)


func useful(fighter: Node3D, item: Dictionary) -> bool:
    if item["type"] == "relique":
        return fighter.relic.is_empty()
    var same: int = fighter.find(item["id"])
    if same >= 0:
        if item["type"] == "arme":
            return fighter.slots[same]["rarity"] < item["rarity"]
        return fighter.slots[same]["count"] < Items.HEALS[item["id"]]["stack"]
    return fighter.slots.has({})


func nearest_loot(fighter: Node3D, reach: float) -> Vector3:
    var best := reach
    var found := Vector3.INF
    var here := fighter.global_position
    for loot in loots:
        var pos: Vector3 = loot["pos"]
        var gap := pos.distance_to(here)
        if gap < best and absf(pos.y - here.y) < 2.5 and useful(fighter, loot["item"]) and not is_outside(pos) and _on_island(pos):
            best = gap
            found = pos
    for i: int in _chests_near(here):
        var chest := chests[i]
        var pos: Vector3 = chest["pos"]
        var gap := pos.distance_to(here)
        if not chest["open"] and gap < best and absf(pos.y - here.y) < 2.5 and not is_outside(pos) and _on_island(pos):
            best = gap
            found = pos
    return found


func _on_island(pos: Vector3) -> bool:
    return Vector2(pos.x, pos.z).length() < island.edge(atan2(pos.z, pos.x)) - 9.0


# Ramasse ce qui est à portée ; les bots ouvrent aussi les coffres.
func pick_up(fighter: Node3D) -> void:
    var here := fighter.global_position
    for i in range(loots.size() - 1, -1, -1):
        if here.distance_squared_to(loots[i]["pos"]) < 3.2 and useful(fighter, loots[i]["item"]):
            _take(fighter, loots[i], false)
    if fighter != player:
        for i: int in _chests_near(here):
            if not chests[i]["open"] and here.distance_squared_to(chests[i]["pos"]) < 5.0:
                open_chest(i, fighter)


# L'hôte accorde l'objet au premier qui le demande.
func _take(fighter: Node3D, loot: Dictionary, exchange: bool) -> void:
    if host:
        tell({"t": "pris", "l": loot["id"], "i": fighter.index, "s": exchange})
        _taken(loot["id"], fighter, exchange)
    elif elapsed - loot["asked"] > 1.0:
        loot["asked"] = elapsed
        net.send({"t": "prendre", "l": loot["id"], "s": exchange})


func _taken(id: int, fighter: Node3D, exchange: bool) -> void:
    for i in loots.size():
        if loots[i]["id"] != id:
            continue
        var item: Dictionary = loots[i]["item"]
        loots[i]["node"].queue_free()
        loots.remove_at(i)
        if not fighter.simulated:
            return
        if not fighter.collect(item):
            var left: Dictionary = fighter.swap(item) if exchange else item
            _drop(fighter.global_position + fighter.global_basis * Vector3(0, 0, -1.2), left)
            if not exchange:
                return
        fighter.play("butin")
        if fighter == player:
            hud.gained(item)
        return


func _drop(pos: Vector3, item: Dictionary) -> void:
    if host:
        spawn_loot([[pos, item]])
    else:
        net.send({"t": "poser", "p": pos, "o": item})


# Ce que le bouton d'action ferait maintenant.
func action_for(fighter: Node3D) -> Dictionary:
    var here := fighter.global_position
    for i: int in _chests_near(here):
        if not chests[i]["open"] and here.distance_squared_to(chests[i]["pos"]) < 6.0:
            return {"text": "OUVRIR LE COFFRE", "chest": i}
    for loot in loots:
        if here.distance_squared_to(loot["pos"]) < 3.6:
            if loot["item"]["type"] == "relique":
                if loot["item"]["id"] == fighter.relic.get("id", ""):
                    continue
                return {"text": "RELIQUE : " + Items.item_name(loot["item"]), "loot": loot, "color": Reliques.LIST[loot["item"]["id"]]["color"]}
            return {"text": "PRENDRE : " + Items.item_name(loot["item"]), "loot": loot, "color": Items.RARITY[loot["item"]["rarity"]]["color"]}
    return {}


func interact(fighter: Node3D) -> void:
    var action := action_for(fighter)
    if action.has("chest"):
        open_chest(action["chest"], fighter)
    elif action.has("loot"):
        _take(fighter, action["loot"], true)


# ---------- Forge céleste ----------

# Énergie rendue par seconde ; les cristaux de l'île rechargent bien plus vite.
func energy_flow(fighter: Node3D) -> float:
    if fighter == player and _near_crystal:
        return 22.0
    return 3.5 * float(fighter.soil["energy"])


func build(fighter: Node3D, kind: String, xf: Transform3D, height: float) -> void:
    _piece_id += 1
    var id := "%d:%d" % [net.my_id if net else 1, _piece_id]
    tell({"t": "forge", "id": id, "k": kind, "x": xf, "h": height, "i": fighter.index})
    _add_piece(id, kind, xf, height, fighter)


func _add_piece(id: String, kind: String, xf: Transform3D, height: float, fighter: Node3D) -> void:
    if pieces.has(id) or not Piece.KINDS.has(kind):
        return
    if pieces.size() >= MAX_PIECES:
        pieces[pieces.keys()[0]].shatter(false)
    var piece := Piece.new()
    piece.setup(self, id, kind, Color(0.25, 0.88, 1.0) if fighter.team == player.team else Color(1.0, 0.5, 0.35), clampf(height, 0.5, Piece.PILLAR))
    add_child(piece)
    piece.global_transform = xf
    pieces[id] = piece
    sound_at("forge", xf.origin)


func hurt_piece(piece: Piece, amount: float) -> void:
    tell({"t": "brise", "id": piece.id, "n": amount})
    piece.damage_piece(amount)


func forget_piece(piece: Piece) -> void:
    pieces.erase(piece.id)


# ---------- Zone ----------

func random_point(radius: float) -> Vector3:
    var p := (next_center + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * radius).limit_length(316.0)
    return Vector3(p.x, island.ground(p.x, p.y), p.y)


# Les équipiers suivent un ennemi connu ou le centre de la zone.
func team_goal(fighter: Node3D) -> Vector3:
    if royale:
        return random_point(minf(next_radius * 0.8, 110.0))
    for other in fighters:
        if other.alive and other.team != fighter.team and randf() < 0.5:
            return other.global_position
    return random_point(next_radius)


func is_outside(pos: Vector3) -> bool:
    return Vector2(pos.x, pos.z).distance_to(zone_center) > zone_radius


func alive_count(side := -1) -> int:
    var count := 0
    for fighter in fighters:
        if fighter.alive and (side < 0 or fighter.team == side):
            count += 1
    return count


# Hôte : choisit le prochain cercle et l'annonce.
func _plan_zone() -> void:
    var plan: Array = _phases[phase]
    var radius: float = plan[2]
    var room := maxf(0.0, minf(zone_radius, 335.0) - radius)
    var center := zone_center + Vector2.from_angle(randf() * TAU) * randf() * room * (0.75 if royale else 0.3)
    center = center.limit_length(maxf(25.0, 290.0 - radius * 0.7))
    _set_zone({"t": "zone", "p": phase, "s": false, "w": plan[0], "c": zone_center, "r": zone_radius, "nc": center, "nr": radius})


func _set_zone(data: Dictionary, share := true) -> void:
    if share:
        tell(data)
    phase = clampi(int(data["p"]), 0, _phases.size() - 1)
    zone_wait = data["w"]
    zone_center = data["c"]
    zone_radius = data["r"]
    _from_center = zone_center
    _from_radius = zone_radius
    next_center = data["nc"]
    next_radius = data["nr"]
    var closing: bool = data["s"]
    if closing and not shrinking:
        hud.toast("La zone rétrécit !")
        play_ui("zone")
    shrinking = closing


func _update_zone(delta: float) -> void:
    zone_wait = maxf(0.0, zone_wait - delta)
    if shrinking:
        var t := clampf(1.0 - zone_wait / float(_phases[phase][1]), 0.0, 1.0)
        zone_center = _from_center.lerp(next_center, t)
        zone_radius = lerpf(_from_radius, next_radius, t)
    if host and zone_wait <= 0.0:
        if not shrinking:
            _set_zone({"t": "zone", "p": phase, "s": true, "w": _phases[phase][1], "c": zone_center, "r": zone_radius, "nc": next_center, "nr": next_radius})
        elif phase < _phases.size() - 1:
            phase += 1
            _plan_zone()
    _zone_mesh.position = Vector3(zone_center.x, 60, zone_center.y)
    _zone_mesh.scale = Vector3(maxf(zone_radius, 0.05), 1, maxf(zone_radius, 0.05))
    if light:
        # Trop loin pour être vu : inutile de repeindre tout l'écran
        var eye := camera_position()
        _zone_mesh.visible = absf(zone_radius - Vector2(eye.x, eye.z).distance_to(zone_center)) < 130.0
    _zone_tick += delta
    if _zone_tick >= 1.0:
        _zone_tick -= 1.0
        for fighter in fighters.duplicate():
            if fighter.alive and fighter.simulated and fighter.state in ["sol", "grappin"] and is_outside(fighter.global_position):
                fighter.take_damage(_phases[phase][3], null)


func _make_zone() -> void:
    var shader := Shader.new()
    shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
void fragment() {
    vec2 p = UV * vec2(140.0, 26.0);
    float line = smoothstep(0.9, 1.0, abs(sin(p.y * 1.6 + TIME * 0.7))) + smoothstep(0.93, 1.0, abs(sin(p.x * 1.6 + sin(p.y + TIME) * 0.6)));
    ALBEDO = mix(vec3(0.42, 0.16, 1.0), vec3(0.5, 0.75, 1.0), clamp(line, 0.0, 1.0));
    // Discret de loin, bien visible quand on s'en approche
    float near = 1.0 - smoothstep(15.0, 75.0, length(VERTEX));
    ALPHA = mix(0.05 + line * 0.02, 0.24 + clamp(line, 0.0, 1.0) * 0.35, near) * smoothstep(0.02, 0.3, UV.y);
}
"""
    var mat := ShaderMaterial.new()
    mat.shader = shader
    var mesh := CylinderMesh.new()
    mesh.top_radius = 1.0
    mesh.bottom_radius = 1.0
    mesh.height = 300.0
    mesh.radial_segments = 72
    mesh.rings = 1
    mesh.cap_top = false
    mesh.cap_bottom = false
    mesh.material = mat
    _zone_mesh.mesh = mesh
    _zone_mesh.scale = Vector3(START_RADIUS, 1, START_RADIUS)
    _zone_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(_zone_mesh)


# ---------- Déroulement ----------

func _physics_process(delta: float) -> void:
    if _online and (Net.current == null or Net.current != net):
        # Liaison perdue : retour au lobby, qui affiche la raison
        set_physics_process(false)
        get_tree().change_scene_to_file("res://scenes/Main.tscn")
        return
    _tick += 1
    if not light:
        player.update_camera(delta)
    climat.update(delta)
    _send_wait += delta
    if net and _send_wait > 0.0625:
        _send_wait = 0.0
        _send_snapshot()
    if waiting:
        _wait_time += delta
        if host and (_ready_peers.size() >= net.players.size() - 1 or _wait_time > 30.0):
            _launch()
        return
    elapsed += delta
    if whale:
        whale.advance(whale.travelled + whale.SPEED * delta)
        if whale.gone():
            whale.queue_free()
            whale = null
    if pause > 0.0:
        _countdown(delta)
        return
    if finished:
        return
    _look_wait += delta
    if player.alive and _look_wait > 0.096:
        _look_wait = 0.0
        if player.state in ["sol", "grappin"]:
            pick_up(player)
        _near_crystal = false
        for crystal in island.crystals:
            if crystal.distance_squared_to(player.global_position) < 30.0:
                _near_crystal = true
                break
        _place_hum()
        var here := island.place_name(player.global_position)
        var where := island.biome_at(player.global_position)
        if royale and player.state == "sol" and not player.frozen:
            if here != _place and here != "":
                hud.place(here, Biomes.LIST[where]["regle"], Biomes.LIST[where]["bas"])
            _place = here
    if not _round_over:
        _update_zone(delta)


func _countdown(delta: float) -> void:
    var before := ceili(pause)
    pause = maxf(0.0, pause - delta)
    if _round_over:
        if pause <= 0.0 and host:
            _start_round()
        elif not host:
            # L'hôte annonce la manche suivante
            pause = maxf(pause, 0.01)
        return
    if ceili(pause) != before and pause > 0.0 and pause < 3.0:
        hud.banner(str(ceili(pause)), "")
        play_ui("clic")
    if pause <= 0.0:
        hud.banner("COMBAT !", "")
        play_ui("zone")
        for fighter in fighters:
            fighter.frozen = false


func _process(delta: float) -> void:
    if light:
        # Trente calculs par seconde suffisent : entre deux, tout glisse d'une position à l'autre
        var part: float = fluid.part()
        if whale and not waiting:
            whale.place(whale.travelled - whale.SPEED * get_physics_process_delta_time() * (1.0 - part))
        for fighter in fighters:
            fighter.present(delta, part)
        player.update_camera(delta)
    var here := camera_position()
    if Engine.get_process_frames() % 20 == 0:
        island.sight(here)
        _turning.clear()
        for loot in loots:
            if here.distance_squared_to(loot["pos"]) < 2500.0:
                _turning.append(loot["spin"])
    for k in _turning.size():
        if is_instance_valid(_turning[k]):
            _turning[k].rotation.y += delta * 1.6


# Le bourdonnement doux du coffre fermé le plus proche aide à le trouver.
func _place_hum() -> void:
    var best := 300.0
    var found := Vector3.INF
    for i: int in _chests_near(player.global_position):
        var chest := chests[i]
        var gap: float = chest["pos"].distance_squared_to(player.global_position)
        if gap < best and not chest["open"]:
            best = gap
            found = chest["pos"]
    if found == Vector3.INF:
        _hum.stop()
        return
    _hum.global_position = found + Vector3(0, 0.6, 0)
    if not _hum.playing:
        _hum.play()


# Un combattant commandé ici vient de tomber : l'hôte met tout le monde d'accord sur l'ordre.
func _on_died(fighter: Node3D, killer: Node3D) -> void:
    var bag := []
    if royale and fighter.global_position.y > -20.0:
        for item: Dictionary in fighter.slots:
            if not item.is_empty() and item["id"] != "pistolet":
                bag.append(item)
        if not fighter.relic.is_empty():
            bag.append(fighter.relic)
    _report_death({"t": "mort", "v": fighter.index, "k": killer.index if killer else -1, "sac": bag, "p": fighter.global_position})


func _report_death(data: Dictionary) -> void:
    if host:
        tell(data)
        _apply_death(data)
    else:
        net.send(data)


func _apply_death(data: Dictionary) -> void:
    var fighter := _who(data, "v")
    var killer := _who(data, "k")
    if fighter == null or fighter.has_meta("mort_%d" % round_index):
        return
    fighter.set_meta("mort_%d" % round_index, true)
    if not fighter.simulated:
        fighter.vanish()
    if killer:
        killer.kills += 1
        if killer.simulated:
            killer.energy = minf(100.0, killer.energy + 30.0)
    if host:
        var list := []
        for item: Dictionary in data["sac"]:
            var k := list.size()
            list.append([data["p"] + Vector3(cos(k * 1.6), 0, sin(k * 1.6)) * (0.9 if k > 0 else 0.0), item])
        if not list.is_empty():
            spawn_loot(list)
    hud.feed(killer, fighter)
    if killer == player:
        hud.eliminated(fighter.display_name)
        play_ui("elimination")
        _notify(Save.progress("elims"))
    if player.focus == fighter:
        # Vue spectateur : un équipier, sinon celui qui t'a éliminé
        player.focus = killer if killer else fighter
        for other in fighters:
            if other.alive and other.team == player.team:
                player.focus = other
        if not player.focus.alive:
            for other in fighters:
                if other.alive:
                    player.focus = other
                    break
    if royale:
        _check_royale()
    else:
        _check_round()


func teams_left() -> int:
    var teams := {}
    for fighter in fighters:
        if fighter.alive:
            teams[fighter.team] = true
    return teams.size()


func team_total() -> int:
    var teams := {}
    for fighter in fighters:
        teams[fighter.team] = true
    return teams.size()


func _check_royale() -> void:
    var left := teams_left()
    if left <= 1:
        finished = true
    if not _done:
        if alive_count(player.team) == 0:
            _done = true
            _finish(false, left + 1)
        elif left <= 1:
            _done = true
            _finish(true, 1)
    if finished:
        hud.game_over()


func _check_round() -> void:
    if _round_over:
        return
    var counts := [alive_count(0), alive_count(1)]
    if counts[0] > 0 and counts[1] > 0:
        return
    _round_over = true
    var winner := 0 if counts[0] > 0 else 1
    var won := winner == player.team
    score[winner] += 1
    if score[winner] >= ROUNDS:
        finished = true
        for f in fighters:
            f.frozen = false
        _finish(won, 1 if won else 2)
        hud.game_over()
        return
    hud.banner("MANCHE GAGNÉE !" if won else "MANCHE PERDUE", "%d  –  %d" % [score[player.team], score[1 - player.team]])
    play_ui("victoire" if won else "defaite")
    pause = 3.2


func _finish(won: bool, place: int) -> void:
    play_ui("victoire" if won else "defaite")
    var coins: int = 20 + player.kills * 15 + (120 if won else maxi(0, 11 - place) * 4)
    var xp: int = 60 + player.kills * 40 + (250 if won else maxi(0, 20 - place) * 6)
    var data := Save.data
    data["games"] = int(data["games"]) + 1
    data["wins"] = int(data["wins"]) + int(won)
    data["elims"] = int(data["elims"]) + player.kills
    data["best"] = maxi(int(data["best"]), player.kills)
    data["coins"] = int(data["coins"]) + coins
    data["xp"] = int(data["xp"]) + xp
    if won:
        Save.progress("victoires")
    Save.store()
    hud.show_end(won, place, coins, xp)


# ---------- En ligne ----------

# Prévient les autres appareils (rien à faire hors ligne).
func tell(data: Dictionary) -> void:
    if net and Net.current == net:
        if not host:
            data["relais"] = true
        net.send(data)


func _who(data: Dictionary, key: String) -> Node3D:
    var i := int(data.get(key, -1))
    return fighters[i] if i >= 0 and i < fighters.size() else null


func _send_snapshot() -> void:
    var out := StreamPeerBuffer.new()
    out.put_u32(_tick)
    var count := 0
    for fighter in fighters:
        if fighter.alive and (fighter.simulated or host and fighter._fresh):
            Reflet.pack(fighter, out)
            count += 1
    if count > 0:
        net.send_fast(out.data_array)


func _on_snapshot(from: int, bytes: PackedByteArray) -> void:
    var data := StreamPeerBuffer.new()
    data.data_array = bytes
    if bytes.size() < 4:
        return
    var stamp := data.get_u32()
    if stamp <= int(_last_packet.get(from, -1)):
        return
    _last_packet[from] = stamp
    while data.get_available_bytes() >= Reflet.SIZE:
        var i := data.get_u8()
        var fighter: Node3D = fighters[i] if i < fighters.size() else null
        if fighter == null or fighter.simulated or not fighter.alive or host and fighter.owner_id != from:
            data.seek(data.get_position() + Reflet.SIZE - 1)
            continue
        fighter.unpack(data)


func _on_left(peer: int) -> void:
    for fighter in fighters:
        if fighter.owner_id == peer and fighter.alive and not fighter.simulated:
            hud.toast("%s a quitté la partie" % fighter.display_name)
            _report_death({"t": "mort", "v": fighter.index, "k": -1, "sac": [], "p": fighter.global_position})


func _on_message(from: int, data: Dictionary) -> void:
    match str(data.get("t", "")):
        "pret":
            _ready_peers[from] = true
            if host and not waiting:
                net.send({"t": "go"}, from)
        "go":
            if waiting:
                _launch()
        "manche":
            if not host:
                _apply_round(data)
        "zone":
            if not host:
                _set_zone(data, false)
        "tir":
            var shooter := _who(data, "i")
            if shooter and not shooter.simulated and Items.WEAPONS.has(data["a"]):
                shooter.echo_shot(data["a"], clampi(int(data["r"]), 0, 3), data["f"])
        "touche":
            var victim := _who(data, "v")
            if victim and victim.simulated:
                victim.take_damage(clampf(float(data["n"]), 0.0, 200.0), _who(data, "d"))
        "pousse":
            var pushed := _who(data, "v")
            if pushed and pushed.simulated:
                pushed.push((data["f"] as Vector3).limit_length(20.0))
        "onde":
            var source := _who(data, "i")
            if source:
                source.play("onde")
                show_wave(source.global_position, source.WAVE_RADIUS)
        "relique":
            var bearer := _who(data, "i")
            if bearer and not bearer.simulated:
                bearer.relic_effect(str(data["k"]), data["p"], data["q"])
        "mort":
            if not host:
                _apply_death(data)
            elif _who(data, "v") and _who(data, "v").owner_id == from:
                _report_death(data)
        "ouvrir":
            if host and int(data["c"]) < chests.size() and _owned_by(from):
                open_chest(int(data["c"]), _owned_by(from))
        "coffre":
            if not host and _who(data, "i"):
                _opened(int(data["c"]), _who(data, "i"))
        "butin":
            if not host:
                for row: Array in data["l"]:
                    _add_loot(row[1], row[2], row[0], data["de"])
        "prendre":
            if host and _owned_by(from):
                for loot in loots:
                    if loot["id"] == data["l"]:
                        _take(_owned_by(from), loot, data["s"])
                        break
        "pris":
            if not host and _who(data, "i"):
                _taken(int(data["l"]), _who(data, "i"), data["s"])
        "poser":
            if host:
                spawn_loot([[data["p"], data["o"]]])
        "forge":
            var maker := _who(data, "i")
            if maker:
                _add_piece(str(data["id"]), str(data["k"]), data["x"], float(data["h"]), maker)
        "brise":
            if pieces.has(data["id"]):
                pieces[data["id"]].damage_piece(float(data["n"]))


func _owned_by(peer: int) -> Node3D:
    for fighter in fighters:
        if fighter.owner_id == peer and not (fighter is Bot):
            return fighter
    return null


# ---------- Effets ----------

func sound_at(id: String, at: Vector3) -> void:
    if at.distance_to(camera_position()) > 90.0:
        return
    _voice = (_voice + 1) % _speakers.size()
    var speaker := _speakers[_voice]
    speaker.global_position = at
    speaker.stream = Sounds.stream(id)
    speaker.play()


func play_ui(id: String) -> void:
    _ui_audio.stream = Sounds.stream(id)
    _ui_audio.play()


func glass(color: Color, alpha: float) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    mat.albedo_color = Color(color, alpha)
    return mat


func _effect(mesh: Mesh, life: float) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(node)
    get_tree().create_timer(life).timeout.connect(node.queue_free)
    return node


func show_tracer(from: Vector3, to: Vector3, color: Color) -> void:
    var length := from.distance_to(to)
    if length < 1.0 or from.distance_to(camera_position()) > 150.0:
        return
    if not _tracers.has(color):
        var mesh := BoxMesh.new()
        mesh.size = Vector3(0.035, 0.035, 1.0)
        mesh.material = glass(color.lerp(Color.WHITE, 0.45), 0.8)
        _tracers[color] = mesh
    var node := _effect(_tracers[color], 0.07)
    var up := Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT
    node.look_at_from_position((from + to) / 2.0, to, up)
    node.scale = Vector3(1, 1, length)


func show_flash(at: Vector3, size: float) -> void:
    if at.distance_to(camera_position()) > 90.0:
        return
    if _flashes.is_empty():
        for k in 4:
            _flashes.append(_flash_mesh())
    var node := _effect(_flashes.pick_random(), 0.05)
    node.position = at
    node.scale = Vector3.ONE * size
    if not at.is_equal_approx(camera_position()):
        node.look_at(camera_position())


func _flash_mesh() -> ArrayMesh:
    var kit := Kit.new()
    for k in 5:
        var a := k * TAU / 5.0 + randf()
        kit.tube([Vector3.ZERO, Vector3(cos(a), sin(a), 0) * 0.09, Vector3(cos(a), sin(a), 0) * randf_range(0.16, 0.26)], [0.03, 0.025, 0.001], Color(1.0, 0.8, 0.35), 4, Kit.GLOW)
    kit.ball(Vector3.ZERO, Vector3.ONE * 0.07, Color(1, 1, 0.85), 6, 4, Kit.GLOW)
    return kit.commit()


# Éclats projetés : impacts, coffres, soins, éliminations.
func show_burst(at: Vector3, color: Color, amount: int, speed: float) -> void:
    if at.distance_to(camera_position()) > 80.0:
        return
    var node := CPUParticles3D.new()
    node.mesh = _burst_mesh
    if not _dusts.has(color):
        _dusts[color] = glass(color, 1.0)
    node.material_override = _dusts[color]
    node.one_shot = true
    node.explosiveness = 1.0
    node.amount = amount
    node.lifetime = 0.5
    node.direction = Vector3.UP
    node.spread = 180.0
    node.initial_velocity_min = speed * 0.5
    node.initial_velocity_max = speed
    node.gravity = Vector3(0, -7, 0)
    node.scale_amount_min = 0.6
    node.scale_amount_max = 1.6
    node.position = at
    add_child(node)
    node.emitting = true
    get_tree().create_timer(0.7).timeout.connect(node.queue_free)


# Petit nuage sous le pied ; le son des pas dépend de l'allure.
func footstep(fighter: Node3D, at: Vector3, fast: bool) -> void:
    var gap := at.distance_to(camera_position())
    if gap < 22.0 and fast:
        show_burst(at + Vector3(0, 0.08, 0), fighter.soil["dust"], 3, 1.6)
    if fighter == player or gap < 18.0:
        _step = (_step + 1) % _step_players.size()
        var speaker := _step_players[_step]
        speaker.global_position = at
        speaker.stream = Sounds.stream("pas_%d" % (randi() % 3))
        speaker.pitch_scale = randf_range(0.9, 1.12)
        speaker.volume_db = -15.0 if fighter == player and not fast else -9.0
        speaker.play()


# Images rémanentes du Sablier : la silhouette refait le chemin à l'envers.
func show_echo(fighter: Node3D, from: Vector3) -> void:
    if from.distance_to(camera_position()) > 90.0:
        return
    var to: Vector3 = fighter.global_position if fighter.simulated else from
    for k in 6:
        var node := _effect(_burst_mesh, 0.3 + k * 0.07)
        node.material_override = glass(Color(0.4, 1.0, 0.75), 0.5)
        node.position = from.lerp(to, k / 5.0) + Vector3(0, 1.0, 0)
        node.scale = Vector3(3.2, 14.0, 3.2)


func launch_star(fighter: Node3D, from: Vector3, to: Vector3) -> void:
    fighter.play("relique_etoile")
    var star := Singularite.new()
    star.setup(self, fighter)
    add_child(star)
    star.global_position = from
    star.create_tween().tween_property(star, "global_position", to, clampf(from.distance_to(to) / 40.0, 0.1, 0.6)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


# Impact du météore : cratère lumineux, éclats, onde au ras du sol.
func show_slam(at: Vector3) -> void:
    show_wave(at - Vector3(0, 0.4, 0), 7.5, Color(1.0, 0.5, 0.2))
    if at.distance_to(camera_position()) > 90.0:
        return
    show_burst(at + Vector3(0, 0.3, 0), Color(1.0, 0.7, 0.3), 26, 10.0)
    show_burst(at + Vector3(0, 0.3, 0), Color(0.35, 0.28, 0.28), 16, 7.0)
    if _crater == null:
        var kit := Kit.new()
        for k in 11:
            var a := k * TAU / 11.0 + 0.3 * sin(k * 2.7)
            var far := 2.6 + 1.5 * absf(sin(k * 4.3))
            var path := []
            for q in 5:
                var t := q / 4.0
                path.append(Vector3(cos(a + 0.24 * sin(q * 2.2 + k)) * far * t, 0.04, sin(a + 0.24 * sin(q * 2.2 + k)) * far * t))
            kit.tube(path, [0.2, 0.13, 0.1, 0.06, 0.005], Color(1.0, 0.5, 0.14), 5, Kit.GLOW, 0.2)
        _crater = kit.commit()
    var node := _effect(_crater, 2.4)
    node.position = at
    node.rotation.y = randf() * TAU
    node.scale = Vector3(0.2, 1, 0.2)
    var tween := node.create_tween()
    tween.tween_property(node, "scale", Vector3.ONE, 0.12)
    tween.tween_interval(1.2)
    tween.tween_property(node, "scale", Vector3(1, 0.01, 1), 0.9)
    if at.distance_to(player.global_position) < 26.0:
        player.shake(1.0 - at.distance_to(player.global_position) / 30.0)


func show_wave(pos: Vector3, radius: float, color := Color(0.3, 0.88, 1.0)) -> void:
    if _wave_mesh == null:
        _wave_mesh = SphereMesh.new()
        _wave_mesh.radius = 1.0
        _wave_mesh.height = 2.0
        _wave_mesh.radial_segments = 28
        _wave_mesh.rings = 14
    var mat := glass(color, 0.5)
    var node := _effect(_wave_mesh, 0.5)
    node.material_override = mat
    node.position = pos + Vector3(0, 0.6, 0)
    node.scale = Vector3.ONE * 0.3
    var tween := create_tween().set_parallel()
    tween.tween_property(node, "scale", Vector3.ONE * radius, 0.35).set_ease(Tween.EASE_OUT)
    tween.tween_property(mat, "albedo_color:a", 0.0, 0.42)
