extends Node
# Jeu en ligne sans serveur à nous : les appareils se parlent directement (WebRTC).
# L'hôte est au centre ; un service public gratuit (PeerServer) sert seulement à se trouver.

signal changed
signal received(from: int, data: Dictionary)
signal snapshot(from: int, bytes: PackedByteArray)
signal left(peer: int)

const Net := preload("res://scripts/reseau.gd")
const Save := preload("res://scripts/save.gd")

const SERVER := "wss://0.peerjs.com/peerjs"
# À augmenter dès que deux versions du jeu ne peuvent plus jouer ensemble
const PREFIX := "skyfall-arena-v4-"
const LETTERS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
const ICE := {"iceServers": [
    {"urls": ["stun:stun.l.google.com:19302"]},
    {"urls": ["turn:eu-0.turn.peerjs.com:3478", "turn:us-0.turn.peerjs.com:3478"], "username": "peerjs", "credential": "peerjsp"},
]}
const SILENCE := 20.0
const PUBLIC_ROOMS := 6

# La connexion en cours, ou null hors ligne
static var current: Net = null
static var last_error := ""

var hosting := false
var public := false
var code := ""
var state := "connexion"       # connexion, salon, partie
var text := "Connexion…"
var my_id := 1
var players: Array = []        # [{id, nom, skin, glider}]
var mode_id := "royale"
var together := false
var countdown := -1.0
var launch := {}

var _peers := {}
var _ws := WebSocketPeer.new()
var _ws_on := false
var _signal_id := ""
var _outbox: Array[Dictionary] = []
var _beat := 0.0
var _ping := 0.0
var _next_id := 2
var _attempt := 0
var _attempt_time := 0.0
var _seeking := false
var _inbox: Array = []


# action : "creer", "rejoindre" ou "rapide"
static func open(tree: SceneTree, action: String, room := "") -> Net:
    close()
    last_error = ""
    if not OS.has_feature("web") and not ClassDB.class_exists("WebRTCLibPeerConnection"):
        # La bibliothèque réseau n'existe pas pour les téléphones Android 32 bits
        last_error = "Cette version ne gère pas le jeu en ligne sur ton appareil. Joue en ligne depuis le site, dans ton navigateur."
        return null
    var net := Net.new()
    current = net
    tree.root.add_child.call_deferred(net)
    net.mode_id = Save.mode()["id"]
    match action:
        "creer":
            net._host(net._random_code(), false)
        "rejoindre":
            net._join(room.to_upper())
        "rapide":
            net._seeking = true
            net._quick()
    return net


static func close(reason := "") -> void:
    if current == null:
        return
    last_error = reason
    var net := current
    current = null
    for id: int in net._peers.keys():
        net._peers[id]["pc"].close()
    net._peers.clear()
    net._ws.close()
    net.queue_free()


func mode() -> Dictionary:
    for m: Dictionary in Save.MODES:
        if m["id"] == mode_id:
            return m
    return Save.MODES[0]


func capacity() -> int:
    if mode_id == "royale":
        return 10
    return int(mode()["team"]) * (1 if together else 2)


func _me() -> Dictionary:
    return {"id": my_id, "nom": Save.data["nom"], "skin": Save.data["skin"], "glider": Save.data["glider"]}


func _random_code() -> String:
    var result := ""
    for i in 5:
        result += LETTERS[randi() % LETTERS.length()]
    return result


# ---------- Trouver les autres ----------

func _host(room: String, open_to_all: bool) -> void:
    hosting = true
    public = open_to_all
    code = room
    my_id = 1
    players = [_me()]
    text = "Création du salon…"
    _dial(PREFIX + room)


func _join(room: String) -> void:
    hosting = false
    code = room
    text = "Recherche du salon…"
    _dial(PREFIX + "j-" + str(randi()) + str(randi() % 9999))


# Partie rapide : on prend le premier salon public libre, ou on le crée.
func _quick() -> void:
    _attempt += 1
    _attempt_time = 0.0
    if _attempt > PUBLIC_ROOMS:
        close("Tous les salons sont pleins, réessaie dans un instant.")
        return
    var room := "public-%s-%d" % [mode_id, _attempt]
    _host(room, true)
    text = "Recherche d'une partie…"


func _dial(id: String) -> void:
    _signal_id = id
    _outbox.clear()
    _attempt_time = 0.0
    _ws.close()
    _ws = WebSocketPeer.new()
    _ws_on = false
    var server := OS.get_environment("SKYFALL_SIGNAL")
    if server == "":
        server = SERVER
    var url := "%s?key=peerjs&id=%s&token=%s&version=1.5.4" % [server, id, str(randi())]
    if _ws.connect_to_url(url) != OK:
        close("Impossible de contacter le service de connexion.")
    changed.emit()


# Messages au format officiel de PeerJS : le service refuse tout le reste.
func _tell(dst: String, type: String, payload := {}) -> void:
    _outbox.append({"type": type, "dst": dst, "payload": payload})


func _poll_signal(delta: float) -> void:
    _ws.poll()
    # Le service peut répondre puis raccrocher aussitôt : on lit avant de regarder l'état
    while _ws.get_available_packet_count() > 0:
        var parsed: Variant = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
        if parsed is Dictionary:
            _on_signal(parsed)
            if current != self:
                return
    var ready_state := _ws.get_ready_state()
    if ready_state == WebSocketPeer.STATE_OPEN:
        _beat += delta
        if _beat > 5.0:
            _beat = 0.0
            _ws.send_text(JSON.stringify({"type": "HEARTBEAT"}))
        if _ws_on:
            for message in _outbox:
                _ws.send_text(JSON.stringify(message))
            _outbox.clear()
    elif ready_state == WebSocketPeer.STATE_CLOSED and state != "partie":
        if state == "connexion" and hosting and not _ws_on and _ws.get_close_code() != -1:
            # Raccroché proprement avant l'accueil : ce nom de salon est déjà pris
            _on_signal({"type": "ID-TAKEN"})
        elif state == "connexion":
            close("Pas de connexion internet, ou service indisponible.")
        elif hosting:
            # Le salon continue avec ceux qui sont là ; on rouvre la porte
            _beat += delta
            if _beat > 3.0:
                _beat = 0.0
                _dial(_signal_id)


func _on_signal(message: Dictionary) -> void:
    var from := str(message.get("src", ""))
    var payload: Dictionary = message["payload"] if message.get("payload") is Dictionary else {}
    match str(message.get("type", "")):
        "OPEN":
            _ws_on = true
            if hosting:
                if state == "connexion":
                    state = "salon"
                    _seeking = false
                    if public:
                        countdown = 45.0
                text = "Salon ouvert"
                changed.emit()
            else:
                var peer := _new_peer(1, PREFIX + code, "dc_" + str(randi()))
                peer["pc"].create_offer()
        "ID-TAKEN":
            if _seeking:
                # Ce salon public existe déjà : on y entre
                _join(code)
            elif state == "connexion":
                _host(_random_code(), false)
        "OFFER":
            if not hosting or from == "":
                return
            # Salon plein : la réponse part par la liaison directe, après « salut »
            if state != "salon" or _peers.size() > 24:
                return
            var peer := _new_peer(_next_id, from, str(payload.get("connectionId", "")).left(40))
            _next_id += 1
            peer["pc"].set_remote_description("offer", _sdp_of(payload))
        "ANSWER":
            if hosting or not _peers.has(1):
                return
            _peers[1]["pc"].set_remote_description("answer", _sdp_of(payload))
        "CANDIDATE":
            for id: int in _peers:
                if _peers[id]["address"] == from:
                    var ice: Dictionary = payload["candidate"] if payload.get("candidate") is Dictionary else {}
                    _peers[id]["pc"].add_ice_candidate(str(ice.get("sdpMid", "")), int(ice.get("sdpMLineIndex", 0)), str(ice.get("candidate", "")))
        "EXPIRE":
            if not hosting and state == "connexion":
                _refused("Aucun salon avec ce code.")
        "ERROR":
            _refused("Le service de connexion a refusé la demande.")


func _sdp_of(payload: Dictionary) -> String:
    return str(payload["sdp"].get("sdp", "")) if payload.get("sdp") is Dictionary else ""


func _refused(reason: String) -> void:
    if _seeking:
        for id: int in _peers.keys():
            _peers[id]["pc"].close()
        _peers.clear()
        _quick()
    else:
        close(reason)


# ---------- Liaisons directes ----------

func _new_peer(id: int, address: String, link: String) -> Dictionary:
    var pc := WebRTCPeerConnection.new()
    var peer := {"address": address, "pc": pc, "open": false, "seen": 0.0, "age": 0.0}
    if pc.initialize(ICE) != OK:
        close("Extrais tout le dossier du .zip avant de lancer le jeu : il manque un fichier pour le jeu en ligne." if OS.has_feature("windows") else "Le jeu en ligne n'est pas disponible sur cet appareil. Essaie la version navigateur.")
        return peer
    pc.session_description_created.connect(func(type: String, sdp: String) -> void:
        pc.set_local_description(type, sdp)
        if type == "offer" and not OS.has_feature("web"):
            # La bibliothèque native ne comprend pas le long message d'accueil des navigateurs :
            # c'est elle qui ouvre la liaison chiffrée, jamais l'inverse
            sdp = sdp.replace("a=setup:actpass", "a=setup:active")
        var payload := {"sdp": {"type": type, "sdp": sdp}, "type": "data", "connectionId": link}
        if type == "offer":
            payload.merge({"label": link, "reliable": true, "serialization": "binary"})
        _tell(address, type.to_upper(), payload))
    pc.ice_candidate_created.connect(func(media: String, index: int, candidate: String) -> void:
        _tell(address, "CANDIDATE", {"candidate": {"candidate": candidate, "sdpMid": media, "sdpMLineIndex": index}, "type": "data", "connectionId": link}))
    peer["sure"] = pc.create_data_channel("sure", {"negotiated": true, "id": 1})
    peer["fast"] = pc.create_data_channel("fast", {"negotiated": true, "id": 2, "ordered": false, "maxRetransmits": 0})
    _peers[id] = peer
    return peer


func _process(delta: float) -> void:
    _poll_signal(delta)
    if current != self:
        return
    if state == "connexion":
        _attempt_time += delta
        if _attempt_time > (9.0 if _seeking else 18.0):
            _attempt_time = 0.0
            _refused("Le salon ne répond pas. Vérifie le code, ou change de réseau.")
            return
    _ping += delta
    var ping := _ping > 2.0
    if ping:
        _ping = 0.0
    for id: int in _peers.keys():
        var peer: Dictionary = _peers.get(id, {})
        if peer.is_empty():
            continue
        var pc: WebRTCPeerConnection = peer["pc"]
        var sure: WebRTCDataChannel = peer["sure"]
        pc.poll()
        peer["seen"] += delta
        peer["age"] += delta
        if not peer["open"]:
            if sure.get_ready_state() == WebRTCDataChannel.STATE_OPEN:
                peer["open"] = true
                peer["seen"] = 0.0
                if not hosting:
                    send({"t": "salut", "moi": _me()})
            elif peer["age"] > 25.0:
                _lost(id)
            continue
        if ping:
            _put(peer, {"t": "ping"})
        while sure.get_available_packet_count() > 0:
            peer["seen"] = 0.0
            var data: Variant = bytes_to_var(sure.get_packet())
            if data is Dictionary:
                _on_message(id, data)
            if current != self:
                return
        var fast: WebRTCDataChannel = peer["fast"]
        while fast.get_available_packet_count() > 0:
            peer["seen"] = 0.0
            snapshot.emit(id, fast.get_packet())
        if peer["seen"] > SILENCE or pc.get_connection_state() in [WebRTCPeerConnection.STATE_FAILED, WebRTCPeerConnection.STATE_CLOSED] or sure.get_ready_state() == WebRTCDataChannel.STATE_CLOSED:
            _lost(id)
            if current != self:
                return
    if hosting and state == "salon" and countdown >= 0.0:
        var before := ceili(countdown)
        countdown = maxf(0.0, countdown - delta)
        if ceili(countdown) != before:
            _share()
        if countdown <= 0.0:
            start()


func _lost(id: int) -> void:
    if not _peers.has(id):
        return
    _peers[id]["pc"].close()
    _peers.erase(id)
    if not hosting:
        if state == "connexion":
            _refused("Liaison impossible entre les deux appareils. Essaie avec le Wi-Fi.")
        else:
            close("L'hôte a quitté la partie.")
        return
    players = players.filter(func(p: Dictionary) -> bool: return p["id"] != id)
    left.emit(id)
    _share()


func _put(peer: Dictionary, data: Dictionary) -> void:
    if peer["open"]:
        peer["sure"].put_packet(var_to_bytes(data))


# L'hôte écrit à tous (ou à un seul) ; un client écrit toujours à l'hôte.
# « relais » : l'hôte transmet le message aux autres clients.
func send(data: Dictionary, to := 0, except := 0) -> void:
    for id: int in _peers:
        if (to == 0 or to == id) and id != except:
            _put(_peers[id], data)


func send_fast(bytes: PackedByteArray) -> void:
    for id: int in _peers:
        var peer: Dictionary = _peers[id]
        if peer["open"] and peer["fast"].get_ready_state() == WebRTCDataChannel.STATE_OPEN and peer["fast"].get_buffered_amount() < 20000:
            peer["fast"].put_packet(bytes)


func _on_message(from: int, data: Dictionary) -> void:
    match str(data.get("t", "")):
        "ping":
            pass
        "salut":
            if not hosting or not (data.get("moi") is Dictionary):
                return
            var others := players.filter(func(p: Dictionary) -> bool: return p["id"] != from)
            if state != "salon" or others.size() >= capacity():
                send({"t": "refus", "texte": "Ce salon est plein ou déjà en partie."}, from)
                return
            var moi: Dictionary = data["moi"]
            players = others
            players.append({"id": from, "nom": clean(str(moi.get("nom", ""))), "skin": str(moi.get("skin", "")), "glider": str(moi.get("glider", ""))})
            if public:
                countdown = maxf(countdown, 15.0) if players.size() < capacity() else 5.0
            _share()
        "refus":
            _refused(str(data.get("texte", "")))
        "salon":
            if hosting:
                return
            my_id = int(data["toi"])
            players = data["liste"]
            mode_id = str(data["mode"])
            together = bool(data["ensemble"])
            public = bool(data["public"])
            countdown = float(data["compte"])
            text = "Salon rejoint"
            _seeking = false
            if state == "connexion":
                state = "salon"
                _ws.close()
            changed.emit()
        "depart":
            if not hosting:
                _go(data)
        _:
            if hosting and data.has("relais"):
                send(data, 0, from)
            if state != "partie":
                return
            if received.get_connections().is_empty():
                _inbox.append([from, data])
            else:
                received.emit(from, data)


# La partie est chargée : elle reçoit ce qui est arrivé pendant le chargement.
func flush() -> void:
    var waiting := _inbox
    _inbox = []
    for row: Array in waiting:
        received.emit(row[0], row[1])


# ---------- Salon ----------

static func clean(value: String) -> String:
    var result := ""
    for c in value.strip_edges():
        if c.unicode_at(0) >= 32 and result.length() < 12:
            result += c
    return result if result != "" else "Joueur"


func _share() -> void:
    for id: int in _peers:
        _put(_peers[id], {"t": "salon", "toi": id, "liste": players, "mode": mode_id, "ensemble": together, "public": public, "compte": countdown})
    changed.emit()


func set_rules(new_mode: String, side_by_side: bool) -> void:
    if not hosting or state != "salon":
        return
    mode_id = new_mode
    together = side_by_side
    _share()


func refresh_me() -> void:
    if hosting:
        players[0] = _me()
        _share()
    elif state == "salon":
        send({"t": "salut", "moi": _me()})


func start() -> void:
    if not hosting or state != "salon":
        return
    var list := players.slice(0, capacity())
    var data := {"t": "depart", "mode": mode_id, "ensemble": together, "graine": randi(), "liste": list}
    send(data)
    _go(data)


func _go(data: Dictionary) -> void:
    launch = data
    state = "partie"
    countdown = -1.0
    _inbox.clear()
    # La porte est fermée pendant la partie : le nom du salon public redevient libre
    _ws.close()
    changed.emit()
    get_tree().change_scene_to_file("res://scenes/Game.tscn")


# De retour au lobby après une partie.
func back_to_room() -> void:
    if state != "partie":
        return
    state = "salon"
    launch = {}
    if hosting:
        text = "Salon ouvert"
        if public:
            # On garde le groupe, mais dans un salon à code
            public = false
            code = _random_code()
        _dial(PREFIX + code)
        _share()
    else:
        text = "En attente de l'hôte…"
    changed.emit()
