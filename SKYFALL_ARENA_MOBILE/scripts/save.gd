extends RefCounted
# Progression du joueur, enregistrée sur l'appareil.

const PATH := "user://skyfall.json"
const MODES := [
    {"id": "royale", "name": "BATTLE ROYALE", "text": "24 combattants, un seul survivant", "team": 1},
    {"id": "duo", "name": "2 V 2", "text": "Par équipe, premier à 3 manches", "team": 2},
    {"id": "trio", "name": "3 V 3", "text": "Par équipe, premier à 3 manches", "team": 3},
    {"id": "cinq", "name": "5 V 5", "text": "Par équipe, premier à 3 manches", "team": 5},
]
const QUESTS := {
    "elims": {"text": "Élimine %d adversaires", "goal": 5, "coins": 100},
    "coffres": {"text": "Ouvre %d coffres", "goal": 8, "coins": 80},
    "grappin": {"text": "Utilise le grappin %d fois", "goal": 15, "coins": 80},
    "forge": {"text": "Forge %d constructions de lumière", "goal": 20, "coins": 90},
    "reliques": {"text": "Active %d fois une relique", "goal": 6, "coins": 110},
    "tetes": {"text": "Réussis %d tirs à la tête", "goal": 5, "coins": 120},
    "victoires": {"text": "Victoires à décrocher : %d", "goal": 1, "coins": 200},
}

static var data := {}


static func load_data() -> void:
    if not data.is_empty():
        return
    data = {
        "coins": 500, "xp": 0, "skin": "nova", "glider": "delta", "mode": 0,
        "skins": ["nova", "kael"], "gliders": ["delta"],
        "games": 0, "wins": 0, "elims": 0, "best": 0,
        "nom": "", "quests": {}, "sens": 1.0, "volume": 0.8, "quality": 0, "plein": true, "images": false, "nettete": -1,
    }
    if FileAccess.file_exists(PATH):
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
        if parsed is Dictionary:
            data.merge(parsed, true)
    for id: String in QUESTS:
        if not data["quests"].has(id):
            data["quests"][id] = {"count": 0, "step": 1}
    if str(data["nom"]) == "":
        data["nom"] = random_name()
    apply_volume()


static func random_name() -> String:
    return ["Comète", "Orage", "Pixel", "Lynx", "Zénith", "Faucon", "Prisme", "Nova"].pick_random() + str(randi_range(10, 99))


static func store() -> void:
    var file := FileAccess.open(PATH, FileAccess.WRITE)
    if file:
        file.store_string(JSON.stringify(data))


static func apply_volume() -> void:
    AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, data["volume"])))


static func high() -> bool:
    if int(data["quality"]) == 0:
        return not (OS.has_feature("mobile") or OS.has_feature("web"))
    return int(data["quality"]) == 2


static func mode() -> Dictionary:
    return MODES[clampi(int(data["mode"]), 0, MODES.size() - 1)]


static func level() -> int:
    return 1 + int(data["xp"]) / 500


# Fait avancer un défi. Renvoie un texte s'il vient d'être réussi.
static func progress(id: String, amount := 1) -> String:
    var quest: Dictionary = data["quests"][id]
    var goal := int(QUESTS[id]["goal"]) * int(quest["step"])
    quest["count"] = int(quest["count"]) + amount
    if int(quest["count"]) < goal:
        return ""
    var coins := int(QUESTS[id]["coins"]) * int(quest["step"])
    quest["count"] = 0
    quest["step"] = int(quest["step"]) + 1
    data["coins"] = int(data["coins"]) + coins
    store()
    return "Défi réussi ! +%d pièces" % coins
