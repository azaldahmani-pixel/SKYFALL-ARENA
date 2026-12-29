extends HTTPRequest
# Une fois par lancement, demande au site le numéro de la dernière version.
# Sans connexion, il ne se passe rien : le jeu marche pareil.

const SITE := "https://azaldahmani-pixel.github.io/SKYFALL-ARENA/"

signal known

static var latest := ""       # vide tant que le site n'a pas répondu
static var _asked := false


static func current() -> String:
    return str(ProjectSettings.get_setting("application/config/version", ""))


static func available() -> bool:
    return latest != "" and newer(latest, current())


static func newer(a: String, b: String) -> bool:
    var left := a.split(".")
    var right := b.split(".")
    for k in maxi(left.size(), right.size()):
        var x := left[k].to_int() if k < left.size() else 0
        var y := right[k].to_int() if k < right.size() else 0
        if x != y:
            return x > y
    return false


func _ready() -> void:
    # Dans le navigateur, c'est le site qui s'en occupe
    if _asked or OS.has_feature("web"):
        return
    timeout = 8.0
    body_size_limit = 2048
    request_completed.connect(_on_answer)
    var address := OS.get_environment("SKYFALL_SITE")
    _asked = request((address if address != "" else SITE) + "version.json") == OK


func _on_answer(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
    if result != RESULT_SUCCESS or code != 200:
        # Le prochain retour au lobby réessaiera
        _asked = false
        return
    var data: Variant = JSON.parse_string(body.get_string_from_utf8())
    if data is Dictionary and data.get("version") is String:
        latest = (data["version"] as String).left(12)
        known.emit()
