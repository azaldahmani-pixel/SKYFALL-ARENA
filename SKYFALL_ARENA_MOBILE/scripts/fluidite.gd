extends Node
# Veille sur la fluidité : ajuste la netteté de la 3D, puis le rythme, selon ce que l'appareil sait faire.

const Save := preload("res://scripts/save.gd")

# Hauteur de l'image 3D, du plus net au plus léger. L'interface reste toujours nette.
const LIGHT := [720.0, 630.0, 540.0, 460.0, 390.0]
const SPAN := 1.0             # durée d'une mesure

static var _step := -1        # conservé d'une partie à l'autre
static var _slow := false     # rythme régulier de 30 images par seconde
static var _ceiling := 0      # netteté déjà essayée et trop lourde

var fps := 0.0
var _high := false
var _free := false            # réglage automatique autorisé
var _time := 0.0
var _frames := 0
var _rest := 5.0
var _good := 0
var _bad := 0
var _before := 0.0
var _env: Environment
var _sun: DirectionalLight3D


func setup(parts: Dictionary) -> void:
    _env = parts["env"]
    _sun = parts["soleil"]
    _high = Save.high()
    _free = not _high or int(Save.data["quality"]) == 0
    if _step < 0:
        # Qualité fluide : on reprend la netteté trouvée la dernière fois
        var known := int(Save.data["nettete"])
        _step = 0 if _high else (clampi(known, 0, LIGHT.size() - 1) if known >= 0 else 2)
    get_viewport().size_changed.connect(_apply)
    _apply()


# Remet les réglages d'origine (le lobby n'en a pas besoin).
static func forget() -> void:
    _step = -1
    _slow = false
    _ceiling = 0
    Save.data["nettete"] = -1


func _exit_tree() -> void:
    if not _high:
        Save.data["nettete"] = _step
        Save.store()
    Engine.physics_ticks_per_second = 60
    Engine.max_fps = 0


func _apply() -> void:
    var view := get_viewport()
    var height := float(DisplayServer.window_get_size().y)
    if _high:
        view.scaling_3d_scale = [1.0, 1.0, 0.8, 0.65, 0.5][_step]
        _sun.shadow_enabled = _step < 1
        _env.glow_enabled = _step < 1
    else:
        view.scaling_3d_scale = clampf(LIGHT[_step] / maxf(height, 720.0), 0.35, 1.0)
    view.mesh_lod_threshold = 1.0 if _high else 6.0
    if _slow:
        Engine.max_fps = 30
        Engine.physics_ticks_per_second = 30
        return
    var rate := DisplayServer.screen_get_refresh_rate()
    if _high and _step < 2 and rate > 70.0:
        # Écran rapide : le jeu avance au même rythme que l'écran
        Engine.physics_ticks_per_second = clampi(roundi(rate), 60, 144)
    else:
        Engine.physics_ticks_per_second = 60
    # Sur téléphone, 60 images bien régulières valent mieux que 75 irrégulières
    Engine.max_fps = 60 if OS.has_feature("mobile") else 0


func height() -> int:
    return roundi(DisplayServer.window_get_size().y * get_viewport().scaling_3d_scale)


func _process(delta: float) -> void:
    if delta > 0.6:
        # Application mise en pause ou chargement : mesure sans valeur
        _time = 0.0
        _frames = 0
        return
    _time += delta
    _frames += 1
    if _time < SPAN:
        return
    fps = _frames / _time
    _time = 0.0
    _frames = 0
    if _rest > 0.0:
        _rest -= SPAN
        return
    if _free and not _slow:
        _judge()


func _judge() -> void:
    if _before > 0.0:
        # Le dernier allègement n'a presque rien changé : c'est le calcul qui limite, pas le dessin
        var useless := fps < _before * 1.07
        _before = 0.0
        if useless and fps < 42.0 and not _high:
            _step = maxi(0, _step - 1)
            _steady()
            return
    if fps < 50.0:
        _bad += 1
        _good = 0
    else:
        _good += 1
        _bad = 0
    if _bad >= 2:
        _bad = 0
        if _step < LIGHT.size() - 1:
            _before = fps
            _step += 1
            _ceiling = _step
            _rest = 2.0
            _apply()
        elif fps < 40.0:
            _steady()
    elif _good >= 8 and not _high and _step > _ceiling:
        _good = 0
        _step -= 1
        _rest = 2.0
        _apply()


# 30 images par seconde parfaitement régulières, et deux fois moins de calcul.
func _steady() -> void:
    _slow = true
    _apply()
