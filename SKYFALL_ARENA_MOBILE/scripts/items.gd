extends RefCounted
# Armes, soins et boucliers : statistiques et modèles 3D.

const Kit := preload("res://scripts/kit.gd")
const Reliques := preload("res://scripts/reliques.gd")

const RARITY := [
    {"name": "Commun", "color": Color(0.68, 0.74, 0.8), "power": 1.0},
    {"name": "Rare", "color": Color(0.16, 0.62, 1.0), "power": 1.06},
    {"name": "Épique", "color": Color(0.72, 0.32, 1.0), "power": 1.12},
    {"name": "Légendaire", "color": Color(1.0, 0.66, 0.12), "power": 1.18},
    {"name": "Relique", "color": Color(0.35, 1.0, 0.82), "power": 1.0},
]
# fore : où la main gauche tient l'arme. kick : recul visuel.
const WEAPONS := {
    "pistolet": {"name": "Pistolet", "damage": 10.0, "delay": 0.19, "auto": false, "mag": 14, "reload": 1.2, "range": 60.0, "spread": 0.009, "pellets": 1, "head": 1.35, "zoom": 55.0, "kick": 0.5, "muzzle": Vector3(0, 0.075, -0.2), "fore": Vector3(-0.02, -0.02, 0.0)},
    "pompe": {"name": "Fusil à pompe", "damage": 6.0, "delay": 0.95, "auto": false, "mag": 6, "reload": 2.8, "range": 30.0, "spread": 0.042, "pellets": 10, "head": 1.35, "zoom": 58.0, "kick": 1.6, "muzzle": Vector3(0, 0.085, -0.62), "fore": Vector3(0, 0.03, -0.27)},
    "assaut": {"name": "Fusil d'assaut", "damage": 7.5, "delay": 0.15, "auto": true, "mag": 30, "reload": 2.1, "range": 110.0, "spread": 0.01, "pellets": 1, "head": 1.35, "zoom": 48.0, "kick": 0.6, "muzzle": Vector3(0, 0.07, -0.63), "fore": Vector3(0, 0.02, -0.28)},
    "sniper": {"name": "Sniper", "damage": 62.0, "delay": 1.5, "auto": false, "mag": 4, "reload": 2.7, "range": 260.0, "spread": 0.03, "pellets": 1, "head": 1.75, "zoom": 16.0, "kick": 2.2, "muzzle": Vector3(0, 0.075, -1.0), "fore": Vector3(0, 0.02, -0.28)},
}
const ORDER := ["pistolet", "pompe", "assaut", "sniper", "kit", "mini", "gros"]
const HEALS := {
    "kit": {"name": "Kit de soins", "time": 4.0, "health": 100.0, "shield": 0.0, "limit": 100.0, "stack": 3, "color": Color(0.3, 1.0, 0.55)},
    "mini": {"name": "Mini bouclier", "time": 1.5, "health": 0.0, "shield": 25.0, "limit": 50.0, "stack": 6, "color": Color(0.3, 0.8, 1.0)},
    "gros": {"name": "Gros bouclier", "time": 3.0, "health": 0.0, "shield": 50.0, "limit": 100.0, "stack": 3, "color": Color(0.35, 0.55, 1.0)},
}

const DARK := Color(0.13, 0.15, 0.2)
const GREY := Color(0.33, 0.37, 0.45)
const LIGHT := Color(0.78, 0.82, 0.88)

static var _cache := {}


static func weapon(id: String, rarity := 0) -> Dictionary:
    return {"type": "arme", "id": id, "rarity": rarity, "ammo": WEAPONS[id]["mag"]}


static func heal(id: String, count := 1) -> Dictionary:
    return {"type": "soin", "id": id, "count": count, "rarity": {"kit": 1, "mini": 1, "gros": 2}[id]}


static func item_name(item: Dictionary) -> String:
    if item["type"] == "relique":
        return Reliques.LIST[item["id"]]["name"]
    return WEAPONS[item["id"]]["name"] if item["type"] == "arme" else HEALS[item["id"]]["name"]


# Renvoie [modèle, pièce mobile, position de la pièce mobile].
static func mesh_of(item: Dictionary) -> Array:
    if item["type"] == "relique":
        return [Reliques.mesh_of(item["id"])]
    var key: String = item["id"] + str(item["rarity"])
    if not _cache.has(key):
        var kit := Kit.new()
        var moving := Kit.new()
        var tint: Color = RARITY[item["rarity"]]["color"]
        match item["id"]:
            "pistolet": _pistol(kit, moving, tint)
            "pompe": _pump(kit, moving, tint)
            "assaut": _rifle(kit, moving, tint)
            "sniper": _sniper(kit, moving, tint)
            "kit": _medkit(kit)
            "mini": _bottle(kit, 0.62)
            "gros": _bottle(kit, 1.0)
        kit.shade = 0.28
        moving.shade = 0.28
        _cache[key] = [kit.commit(true), moving.commit(true)]
    return _cache[key]


static func _trigger(kit: Kit, z := -0.02) -> void:
    kit.tube([Vector3(0, 0.015, z + 0.02), Vector3(0, -0.025, z + 0.005), Vector3(0, -0.032, z - 0.03), Vector3(0, -0.02, z - 0.055), Vector3(0, 0.012, z - 0.06)], [0.004, 0.004, 0.004, 0.004, 0.004], DARK, 6)
    kit.tube([Vector3(0, 0.012, z - 0.02), Vector3(0, -0.008, z - 0.025), Vector3(0, -0.02, z - 0.015)], [0.004, 0.004, 0.003], LIGHT, 6, Kit.METAL)


static func _grip(kit: Kit, color: Color) -> void:
    kit.extrude([[-0.005, 0.03], [0.045, 0.03], [0.055, -0.02], [0.085, -0.105], [0.035, -0.118], [0.012, -0.05]], 0.017, color, 0.007)
    for k in 4:
        kit.box(Vector3(0, -0.035 - k * 0.018, 0.04 + k * 0.006), Vector3(0.037, 0.006, 0.034), color.darkened(0.35), 0.002)


static func _pistol(kit: Kit, moving: Kit, tint: Color) -> void:
    _grip(kit, DARK)
    kit.extrude([[0.05, 0.05], [0.045, 0.02], [-0.03, 0.02], [-0.09, 0.03], [-0.17, 0.035], [-0.17, 0.052]], 0.015, GREY, 0.004)
    _trigger(kit, 0.0)
    moving.extrude([[0.065, 0.095], [0.055, 0.05], [-0.18, 0.05], [-0.19, 0.06], [-0.185, 0.1], [0.05, 0.103]], 0.018, LIGHT, 0.006, Kit.METAL)
    for k in 4:
        moving.box(Vector3(0, 0.077, 0.045 - k * 0.011), Vector3(0.039, 0.036, 0.004), DARK)
    moving.box(Vector3(0, 0.079, -0.09), Vector3(0.038, 0.008, 0.1), tint, 0.0, Kit.GLOW)
    moving.box(Vector3(0, 0.108, 0.045), Vector3(0.022, 0.012, 0.01), DARK)
    moving.box(Vector3(0, 0.108, -0.17), Vector3(0.006, 0.012, 0.01), tint, 0.0, Kit.GLOW)
    kit.lathe(Vector3(0, 0.075, -0.18), Vector3.FORWARD, [[0, 0.011], [0.022, 0.011], [0.022, 0.006], [0.0, 0.005]], DARK, 12, Kit.METAL)


static func _rifle(kit: Kit, moving: Kit, tint: Color) -> void:
    var body := Color(0.87, 0.9, 0.95)
    _grip(kit, DARK)
    _trigger(kit)
    # Carcasse, en deux tons
    kit.extrude([[0.1, 0.1], [0.1, 0.035], [0.03, 0.01], [-0.17, 0.0], [-0.21, 0.02], [-0.21, 0.1], [-0.15, 0.118], [0.07, 0.118]], 0.023, GREY, 0.006)
    kit.extrude([[0.085, 0.108], [0.07, 0.06], [-0.05, 0.05], [-0.09, 0.075], [-0.2, 0.075], [-0.2, 0.108]], 0.0265, body, 0.005)
    # Crosse
    kit.extrude([[0.1, 0.1], [0.1, 0.045], [0.19, 0.03], [0.24, -0.035], [0.315, -0.05], [0.33, -0.04], [0.33, 0.1], [0.3, 0.112], [0.2, 0.108]], 0.018, body, 0.007)
    kit.extrude([[0.2, 0.075], [0.24, 0.01], [0.295, 0.0], [0.295, 0.075]], 0.0195, DARK, 0.003)
    kit.box(Vector3(0, 0.03, 0.335), Vector3(0.036, 0.16, 0.018), DARK, 0.007)
    # Garde-main ajouré
    kit.extrude([[-0.2, 0.108], [-0.2, 0.018], [-0.4, 0.03], [-0.45, 0.055], [-0.45, 0.092], [-0.42, 0.108]], 0.025, body, 0.008)
    for k in 4:
        kit.extrude([[-0.24 - k * 0.045, 0.082], [-0.225 - k * 0.045, 0.055], [-0.25 - k * 0.045, 0.055], [-0.265 - k * 0.045, 0.082]], 0.0262, DARK, 0.001)
    kit.extrude([[-0.23, 0.044], [-0.235, 0.036], [-0.41, 0.045], [-0.4, 0.052]], 0.0258, tint, 0.001, Kit.GLOW)
    kit.extrude([[0.05, 0.092], [0.045, 0.082], [-0.06, 0.082], [-0.065, 0.092]], 0.0272, tint, 0.001, Kit.GLOW)
    # Canon et frein de bouche
    kit.lathe(Vector3(0, 0.07, -0.44), Vector3.FORWARD, [[0, 0.013], [0.1, 0.013], [0.1, 0.019], [0.115, 0.021], [0.18, 0.021], [0.19, 0.017], [0.19, 0.008], [0.15, 0.007]], DARK, 14, Kit.METAL)
    for k in 3:
        kit.box(Vector3(0, 0.07, -0.565 - k * 0.018), Vector3(0.044, 0.012, 0.007), Color(0.02, 0.02, 0.03))
    # Rail et viseur holographique
    kit.box(Vector3(0, 0.122, -0.13), Vector3(0.022, 0.01, 0.4), DARK, 0.002)
    for k in 12:
        kit.box(Vector3(0, 0.129, 0.05 - k * 0.032), Vector3(0.024, 0.006, 0.014), GREY)
    kit.box(Vector3(0, 0.14, -0.03), Vector3(0.036, 0.018, 0.08), DARK, 0.005)
    for s: float in [-1.0, 1.0]:
        kit.box(Vector3(s * 0.018, 0.168, -0.045), Vector3(0.006, 0.045, 0.045), DARK, 0.002)
    kit.box(Vector3(0, 0.192, -0.045), Vector3(0.042, 0.006, 0.045), DARK, 0.002)
    kit.box(Vector3(0, 0.168, -0.05), Vector3(0.006, 0.006, 0.002), Color(1, 0.25, 0.3), 0.0, Kit.GLOW)
    kit.box(Vector3(0, 0.124, -0.4), Vector3(0.008, 0.048, 0.016), DARK, 0.002)
    # Chargeur courbé (pièce mobile)
    moving.extrude([[-0.075, 0.015], [-0.138, 0.012], [-0.148, -0.06], [-0.178, -0.14], [-0.168, -0.155], [-0.118, -0.165], [-0.09, -0.08]], 0.015, DARK, 0.005)
    for k in 3:
        moving.extrude([[-0.088 - k * 0.012, -0.035 - k * 0.04], [-0.138 - k * 0.012, -0.03 - k * 0.04], [-0.141 - k * 0.012, -0.04 - k * 0.04], [-0.091 - k * 0.012, -0.045 - k * 0.04]], 0.0165, GREY, 0.001)


static func _pump(kit: Kit, moving: Kit, tint: Color) -> void:
    var wood := Color(0.62, 0.3, 0.13)
    _grip(kit, wood.darkened(0.15))
    _trigger(kit)
    kit.extrude([[0.075, 0.105], [0.085, 0.05], [0.05, 0.015], [-0.13, 0.01], [-0.16, 0.03], [-0.16, 0.112], [-0.02, 0.122], [0.05, 0.12]], 0.024, GREY, 0.007, Kit.METAL)
    kit.extrude([[-0.02, 0.095], [-0.03, 0.07], [-0.11, 0.07], [-0.11, 0.095]], 0.0252, Color(0.05, 0.05, 0.07), 0.001)
    kit.extrude([[0.055, 0.045], [0.05, 0.037], [-0.13, 0.03], [-0.13, 0.038]], 0.0255, tint, 0.001, Kit.GLOW)
    # Crosse en bois
    kit.extrude([[0.075, 0.105], [0.08, 0.045], [0.15, 0.04], [0.22, -0.01], [0.31, -0.05], [0.335, -0.045], [0.335, 0.075], [0.32, 0.09], [0.18, 0.092]], 0.02, wood, 0.009)
    kit.box(Vector3(0, 0.016, 0.34), Vector3(0.04, 0.135, 0.02), DARK, 0.008)
    # Double tube
    kit.lathe(Vector3(0, 0.088, -0.15), Vector3.FORWARD, [[0, 0.018], [0.44, 0.018], [0.44, 0.022], [0.47, 0.022], [0.47, 0.014], [0.4, 0.013]], DARK, 16, Kit.METAL)
    kit.lathe(Vector3(0, 0.046, -0.15), Vector3.FORWARD, [[0, 0.015], [0.36, 0.015], [0.36, 0.019], [0.385, 0.019], [0.39, 0.012], [0.39, 0.0]], GREY, 14, Kit.METAL)
    kit.box(Vector3(0, 0.068, -0.52), Vector3(0.03, 0.05, 0.02), DARK, 0.005)
    # Bouclier thermique perforé et guidon
    kit.extrude([[-0.16, 0.12], [-0.16, 0.104], [-0.42, 0.104], [-0.43, 0.112], [-0.42, 0.12]], 0.014, DARK, 0.004)
    for k in 6:
        kit.box(Vector3(0, 0.1205, -0.19 - k * 0.04), Vector3(0.012, 0.004, 0.022), GREY)
    kit.box(Vector3(0, 0.113, -0.6), Vector3(0.006, 0.018, 0.014), DARK, 0.002)
    kit.box(Vector3(0, 0.12, -0.594), Vector3(0.0055, 0.007, 0.004), tint, 0.0, Kit.GLOW)
    # Cartouches sur le côté
    for k in 5:
        kit.lathe(Vector3(-0.034, 0.045, 0.045 - k * 0.032), Vector3.UP, [[0, 0.0, Color(0.9, 0.7, 0.25)], [0, 0.0115, Color(0.9, 0.7, 0.25)], [0.016, 0.0115], [0.055, 0.0105], [0.055, 0.0]], Color(0.85, 0.12, 0.12), 10)
    # Pompe striée (pièce mobile)
    var rings := [[0.0, 0.0], [0.0, 0.026]]
    for k in 7:
        rings.append_array([[0.008 + k * 0.021, 0.03], [0.018 + k * 0.021, 0.03], [0.02 + k * 0.021, 0.026]])
    rings.append([0.155, 0.0])
    moving.lathe(Vector3(0, 0.046, -0.24), Vector3.FORWARD, rings, wood, 16)


static func _sniper(kit: Kit, moving: Kit, tint: Color) -> void:
    var body := Color(0.2, 0.3, 0.28)
    _grip(kit, DARK)
    _trigger(kit)
    kit.extrude([[0.11, 0.1], [0.1, 0.03], [0.03, 0.01], [-0.17, 0.0], [-0.36, 0.022], [-0.4, 0.045], [-0.4, 0.085], [-0.2, 0.1]], 0.024, body, 0.008)
    kit.extrude([[0.1, 0.115], [0.1, 0.085], [-0.22, 0.085], [-0.24, 0.115]], 0.02, GREY, 0.006, Kit.METAL)
    kit.extrude([[-0.2, 0.05], [-0.205, 0.04], [-0.37, 0.05], [-0.36, 0.058]], 0.0255, tint, 0.001, Kit.GLOW)
    # Crosse squelette avec appui-joue
    kit.extrude([[0.1, 0.1], [0.1, 0.065], [0.32, 0.055], [0.36, 0.06], [0.36, 0.098]], 0.017, body, 0.006)
    kit.extrude([[0.13, 0.066], [0.17, 0.066], [0.3, -0.04], [0.36, -0.055], [0.36, -0.03], [0.32, -0.015]], 0.015, body, 0.005)
    kit.extrude([[0.33, 0.07], [0.33, -0.05], [0.365, -0.055], [0.365, 0.098]], 0.017, body, 0.005)
    kit.box(Vector3(0, 0.022, 0.372), Vector3(0.036, 0.16, 0.018), DARK, 0.007)
    kit.box(Vector3(0, 0.11, 0.23), Vector3(0.036, 0.03, 0.13), DARK, 0.011)
    # Canon long cannelé et frein de bouche
    kit.lathe(Vector3(0, 0.078, -0.24), Vector3.FORWARD, [[0, 0.02], [0.16, 0.019], [0.18, 0.0145], [0.62, 0.0125], [0.62, 0.022], [0.64, 0.024], [0.66, 0.024], [0.665, 0.017], [0.685, 0.017], [0.69, 0.024], [0.74, 0.022], [0.75, 0.017], [0.75, 0.008], [0.7, 0.007]], DARK, 16, Kit.METAL)
    # Lunette
    kit.lathe(Vector3(0, 0.172, 0.11), Vector3.FORWARD, [[0.004, 0.0, Color(0.1, 0.3, 0.45)], [0.004, 0.022], [0.0, 0.029], [0.055, 0.029], [0.075, 0.019], [0.16, 0.019], [0.16, 0.024], [0.2, 0.024], [0.2, 0.019], [0.255, 0.019], [0.3, 0.036], [0.375, 0.037], [0.375, 0.031], [0.36, 0.03]], DARK, 18)
    kit.lathe(Vector3(0, 0.172, -0.253), Vector3.FORWARD, [[0.0, 0.031], [0.004, 0.0]], tint.lerp(Color(0.3, 0.8, 1), 0.5), 18, Kit.GLOW)
    kit.lathe(Vector3(0, 0.19, -0.07), Vector3.UP, [[0, 0.013], [0.022, 0.013], [0.022, 0.0]], GREY, 12, Kit.METAL)
    kit.lathe(Vector3(0.018, 0.172, -0.07), Vector3.RIGHT, [[0, 0.013], [0.02, 0.013], [0.02, 0.0]], GREY, 12, Kit.METAL)
    for z: float in [0.02, -0.13]:
        kit.box(Vector3(0, 0.132, z), Vector3(0.026, 0.045, 0.026), GREY, 0.005, Kit.METAL)
    # Chargeur et bipied replié
    kit.extrude([[-0.08, 0.01], [-0.16, 0.005], [-0.165, -0.065], [-0.085, -0.06]], 0.015, DARK, 0.005)
    for s: float in [-1.0, 1.0]:
        kit.tube([Vector3(s * 0.012, 0.06, -0.375), Vector3(s * 0.027, 0.056, -0.43), Vector3(s * 0.027, 0.056, -0.6)], [0.007, 0.006, 0.005], GREY, 8, Kit.METAL)
        kit.ball(Vector3(s * 0.027, 0.056, -0.605), Vector3(0.009, 0.009, 0.013), DARK, 8, 6)
    kit.lathe(Vector3(0, 0.078, -0.415), Vector3.FORWARD, [[0, 0.016], [0.004, 0.026], [0.036, 0.026], [0.04, 0.016]], GREY, 14, Kit.METAL)
    # Culasse (pièce mobile)
    moving.lathe(Vector3(0, 0.098, 0.12), Vector3.FORWARD, [[0, 0.0], [0, 0.013], [0.09, 0.013], [0.09, 0.0]], LIGHT, 12, Kit.METAL)
    moving.tube([Vector3(0.01, 0.098, 0.07), Vector3(0.045, 0.085, 0.075), Vector3(0.06, 0.06, 0.08)], [0.006, 0.006, 0.006], LIGHT, 8, Kit.METAL)
    moving.ball(Vector3(0.062, 0.053, 0.081), Vector3.ONE * 0.013, DARK, 10, 8)


static func _medkit(kit: Kit) -> void:
    var white := Color(0.94, 0.96, 0.98)
    var green := Color(0.12, 0.78, 0.45)
    kit.box(Vector3(0, 0, 0), Vector3(0.34, 0.24, 0.15), white, 0.03)
    kit.box(Vector3(0, 0.015, 0), Vector3(0.35, 0.022, 0.16), green, 0.006)
    kit.box(Vector3(0, -0.095, 0), Vector3(0.345, 0.03, 0.155), green.darkened(0.25), 0.01)
    for s: float in [-1.0, 1.0]:
        kit.box(Vector3(0, -0.02, s * 0.076), Vector3(0.12, 0.04, 0.01), green, 0.004, Kit.GLOW)
        kit.box(Vector3(0, -0.02, s * 0.076), Vector3(0.04, 0.12, 0.01), green, 0.004, Kit.GLOW)
        kit.box(Vector3(s * 0.1, 0.02, -0.08), Vector3(0.035, 0.05, 0.014), GREY, 0.005, Kit.METAL)
    kit.tube([Vector3(-0.07, 0.115, 0), Vector3(-0.065, 0.16, 0), Vector3(-0.03, 0.175, 0), Vector3(0.03, 0.175, 0), Vector3(0.065, 0.16, 0), Vector3(0.07, 0.115, 0)], [0.012, 0.012, 0.012, 0.012, 0.012, 0.012], DARK, 8)


static func _bottle(kit: Kit, size: float) -> void:
    kit.xf = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
    var liquid := Color(0.12, 0.55, 1.0)
    var metal := Color(0.75, 0.82, 0.92)
    # Socle, liquide lumineux, armature et bouchon
    kit.lathe(Vector3(0, -0.17, 0), Vector3.UP, [[0, 0.0], [0, 0.075], [0.015, 0.09], [0.045, 0.09], [0.055, 0.078]], metal, 18, Kit.METAL)
    kit.lathe(Vector3(0, -0.115, 0), Vector3.UP, [[0, 0.076], [0.03, 0.088], [0.12, 0.088], [0.17, 0.06], [0.195, 0.034]], liquid, 18, Kit.GLOW)
    kit.lathe(Vector3(0, 0.07, 0), Vector3.UP, [[0, 0.036], [0.01, 0.044], [0.03, 0.044], [0.035, 0.034], [0.065, 0.034], [0.065, 0.041], [0.1, 0.038], [0.105, 0.0]], metal, 16, Kit.METAL)
    for k in 4:
        var a := k * PI / 2.0 + PI / 4.0
        var d := Vector3(cos(a), 0, sin(a))
        kit.tube([d * 0.086 + Vector3(0, -0.12, 0), d * 0.095 + Vector3(0, -0.07, 0), d * 0.093 + Vector3(0, 0.01, 0), d * 0.045 + Vector3(0, 0.085, 0)], [0.008, 0.008, 0.008, 0.007], metal, 7, Kit.METAL)
    kit.ball(Vector3(0, -0.05, -0.088), Vector3(0.032, 0.036, 0.008), Color(0.85, 0.97, 1), 12, 8, Kit.GLOW)
