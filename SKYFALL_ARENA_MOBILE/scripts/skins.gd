extends RefCounted
# Catalogue des skins et fabrication de leur modèle 3D.

const Kit := preload("res://scripts/kit.gd")

# Os du squelette : [nom, parent, position au repos]
const BONES := [
    ["bassin", -1, Vector3(0, 0.95, 0)], ["dos", 0, Vector3(0, 1.08, 0)], ["torse", 1, Vector3(0, 1.26, 0)],
    ["cou", 2, Vector3(0, 1.49, 0)], ["tete", 3, Vector3(0, 1.57, 0)],
    ["bras_g", 2, Vector3(-0.2, 1.43, 0)], ["avant_bras_g", 5, Vector3(-0.2, 1.16, 0)], ["main_g", 6, Vector3(-0.2, 0.92, 0)],
    ["bras_d", 2, Vector3(0.2, 1.43, 0)], ["avant_bras_d", 8, Vector3(0.2, 1.16, 0)], ["main_d", 9, Vector3(0.2, 0.92, 0)],
    ["cuisse_g", 0, Vector3(-0.095, 0.92, 0)], ["tibia_g", 11, Vector3(-0.1, 0.5, 0)], ["pied_g", 12, Vector3(-0.1, 0.09, 0)],
    ["cuisse_d", 0, Vector3(0.095, 0.92, 0)], ["tibia_d", 14, Vector3(0.1, 0.5, 0)], ["pied_d", 15, Vector3(0.1, 0.09, 0)],
    ["cape_1", 2, Vector3(0, 1.43, 0.12)], ["cape_2", 17, Vector3(0, 1.08, 0.16)], ["cape_3", 18, Vector3(0, 0.72, 0.19)],
    ["natte_1", 4, Vector3(0, 1.78, 0.12)], ["natte_2", 20, Vector3(0, 1.56, 0.2)],
]

const LIST := {
    "nova": {"name": "Nova", "rarity": 0, "price": 0, "text": "Pilote d'élite de l'île céleste.", "slim": true, "skin": Color(0.96, 0.76, 0.64), "hair": "carre", "hair_color": Color(0.1, 0.72, 0.9), "top": Color(0.98, 0.955, 0.92), "top2": Color(0.12, 0.32, 0.72), "pants": Color(0.12, 0.16, 0.3), "boots": Color(0.98, 0.955, 0.92), "gloves": Color(0.12, 0.32, 0.72), "accent": Color(0.2, 0.9, 1.0), "eyes": Color(0.12, 0.5, 0.75), "mood": [0.12, 0.35], "gear": ["veste", "sac"]},
    "kael": {"name": "Kael", "rarity": 0, "price": 0, "text": "Explorateur des ruines, toujours prêt.", "slim": false, "skin": Color(0.78, 0.54, 0.38), "hair": "pics", "hair_color": Color(0.3, 0.17, 0.1), "top": Color(0.17, 0.55, 0.4), "top2": Color(0.95, 0.62, 0.18), "pants": Color(0.42, 0.36, 0.27), "boots": Color(0.32, 0.2, 0.13), "gloves": Color(0.24, 0.16, 0.12), "accent": Color(1.0, 0.72, 0.2), "eyes": Color(0.36, 0.5, 0.2), "mood": [0.3, 1.0], "gear": ["veste", "lunettes", "sac", "foulard", "pans"]},
    "volta": {"name": "Volta", "rarity": 1, "price": 400, "text": "Plus rapide que la foudre.", "slim": true, "skin": Color(0.9, 0.7, 0.55), "hair": "aucun", "hair_color": Color.BLACK, "top": Color(1.0, 0.78, 0.08), "top2": Color(0.1, 0.1, 0.13), "pants": Color(0.12, 0.12, 0.16), "boots": Color(1.0, 0.78, 0.08), "gloves": Color(0.1, 0.1, 0.13), "accent": Color(0.4, 0.95, 1.0), "gear": ["casque", "plaques", "eclair"]},
    "corail": {"name": "Corail", "rarity": 1, "price": 400, "text": "Reine des plages et du lac Miroir.", "slim": true, "skin": Color(0.55, 0.35, 0.25), "hair": "queue", "hair_color": Color(1.0, 0.4, 0.45), "top": Color(1.0, 0.45, 0.4), "top2": Color(0.98, 0.93, 0.85), "pants": Color(0.12, 0.55, 0.6), "boots": Color(0.98, 0.93, 0.85), "gloves": Color(0.12, 0.55, 0.6), "accent": Color(1.0, 0.85, 0.4), "eyes": Color(0.72, 0.42, 0.12), "mood": [0.05, 0.8], "gear": ["veste", "ailerons"]},
    "kage": {"name": "Kage", "rarity": 2, "price": 900, "text": "On ne le voit qu'une fois.", "slim": false, "skin": Color(0.88, 0.68, 0.54), "hair": "capuche", "hair_color": Color(0.1, 0.09, 0.16), "top": Color(0.13, 0.11, 0.2), "top2": Color(0.42, 0.18, 0.75), "pants": Color(0.1, 0.09, 0.15), "boots": Color(0.2, 0.16, 0.3), "gloves": Color(0.2, 0.16, 0.3), "accent": Color(0.85, 0.35, 1.0), "eyes": Color(0.55, 0.28, 0.9), "mood": [0.75, 0.0], "gear": ["masque", "echarpe", "katana", "plaques"]},
    "aurora": {"name": "Aurora", "rarity": 2, "price": 900, "text": "Gardienne des cristaux de glace.", "slim": true, "skin": Color(0.98, 0.84, 0.78), "hair": "queue", "hair_color": Color(0.88, 0.9, 1.0), "top": Color(0.72, 0.86, 1.0), "top2": Color(0.35, 0.42, 0.85), "pants": Color(0.95, 0.94, 0.95), "boots": Color(0.35, 0.42, 0.85), "gloves": Color(0.35, 0.42, 0.85), "accent": Color(0.55, 0.9, 1.0), "eyes": Color(0.3, 0.55, 0.85), "mood": [0.4, -0.2], "gear": ["armure", "couronne", "cape", "pans"]},
    "solaris": {"name": "Solaris", "rarity": 3, "price": 1600, "text": "Le titan qui porte le soleil.", "slim": false, "skin": Color(0.6, 0.4, 0.28), "hair": "aucun", "hair_color": Color.BLACK, "top": Color(0.98, 0.72, 0.2), "top2": Color(0.45, 0.08, 0.12), "pants": Color(0.25, 0.08, 0.12), "boots": Color(0.98, 0.72, 0.2), "gloves": Color(0.98, 0.72, 0.2), "accent": Color(1.0, 0.45, 0.12), "gear": ["heaume", "armure", "cape"]},
    "vortex": {"name": "Vortex", "rarity": 3, "price": 1600, "text": "Venu de l'autre côté du portail.", "slim": false, "skin": Color(0.35, 0.3, 0.6), "hair": "aucun", "hair_color": Color.BLACK, "top": Color(0.12, 0.14, 0.28), "top2": Color(0.05, 0.05, 0.12), "pants": Color(0.08, 0.09, 0.18), "boots": Color(0.2, 0.24, 0.5), "gloves": Color(0.2, 0.24, 0.5), "accent": Color(0.2, 1.0, 0.85), "gear": ["visiere", "armure", "cape", "neons", "anneau"]},
}

static var _cache := {}


static func mesh_of(id: String) -> ArrayMesh:
    if not _cache.has(id):
        var d: Dictionary = LIST[id].duplicate()
        # Teintes calmées : en plein soleil, une couleur trop vive perd tous ses reliefs
        for part: String in ["skin", "hair_color", "top", "top2", "pants", "boots", "gloves"]:
            var c: Color = d[part]
            d[part] = Color.from_hsv(c.h, c.s * (1.0 if part == "skin" else 0.92), c.v * lerpf(1.0, 0.84, smoothstep(0.45, 0.95, c.v)))
        _cache[id] = _build(d)
    return _cache[id]


static func _build(d: Dictionary) -> ArrayMesh:
    var kit := Kit.new()
    kit.skinned = true
    kit.shade = 0.34
    var gear: Array = d["gear"]
    _torso(kit, d, gear)
    for side: float in [-1.0, 1.0]:
        _arm(kit, d, gear, side)
        _leg(kit, d, gear, side)
    _head(kit, d, gear)
    _extras(kit, d, gear)
    return kit.commit(true)


static func _torso(kit: Kit, d: Dictionary, gear: Array) -> void:
    var slim: bool = d["slim"]
    var s := 0.9 if slim else 1.0
    var top: Color = d["top"]
    var top2: Color = d["top2"]
    var pants: Color = d["pants"]
    var hip := 1.04 if slim else 0.98
    # Bassin puis buste, d'un seul tenant pour des plis souples
    kit.loft([
        [Vector3(0, 0.84, 0.0), 0.1 * hip, 0.075, pants, [0, 1.0], 2.4],
        [Vector3(0, 0.88, 0.0), 0.15 * hip, 0.108, pants, [0, 1.0], 2.4],
        [Vector3(0, 0.95, 0.0), 0.162 * hip, 0.116, pants, [0, 1.0], 2.4],
        [Vector3(0, 1.02, 0.0), 0.15 * s, 0.106, pants, [0, 0.7, 1, 0.3], 2.4],
    ], 18)
    kit.loft([
        [Vector3(0, 0.99, 0.0), 0.158 * s, 0.114, top, [0, 0.8, 1, 0.2], 2.4],
        [Vector3(0, 1.04, 0.0), 0.15 * s, 0.107, top, [0, 0.4, 1, 0.6], 2.4],
        [Vector3(0, 1.12, 0.0), 0.143 * s, 0.1, top, [1, 1.0], 2.4],
        [Vector3(0, 1.2, -0.004), 0.156 * s, 0.108, top, [1, 0.5, 2, 0.5], 2.5],
        [Vector3(0, 1.3, -0.01), 0.18 * s, 0.128 if slim else 0.124, top, [2, 1.0], 2.6],
        [Vector3(0, 1.36, -0.008), 0.186 * s, 0.124, top, [2, 1.0], 2.6],
        [Vector3(0, 1.42, 0.0), 0.178 * s, 0.11, top, [2, 1.0], 2.4],
        [Vector3(0, 1.465, 0.005), 0.125 * s, 0.085, top, [2, 1.0], 2.2],
        [Vector3(0, 1.49, 0.008), 0.075, 0.066, top, [2, 0.7, 3, 0.3]],
    ], 20)
    # Cou
    var masked := "casque" in gear or "heaume" in gear or "visiere" in gear
    var neck: Color = top2 if masked else d["skin"]
    if masked:
        for r in 4:
            kit.loft([[Vector3(0, 1.485 + r * 0.02, 0.004), 0.05, 0.052, neck, [2, 0.5, 4, 0.5]], [Vector3(0, 1.495 + r * 0.02, 0.004), 0.071, 0.074, neck, [2, 0.5, 4, 0.5]], [Vector3(0, 1.505 + r * 0.02, 0.004), 0.05, 0.052, neck, [2, 0.5, 4, 0.5]]], 14)
    kit.loft([[Vector3(0, 1.45, 0.006), 0.052, 0.052, neck, [2, 0.5, 3, 0.5]], [Vector3(0, 1.52, 0.004), 0.047, 0.049, neck, [3, 1.0]], [Vector3(0, 1.6, 0.0), 0.05, 0.055, neck, [4, 1.0]]], 12)
    # Ceinture et boucle
    kit.bind = [0, 1.0]
    kit.loft([[Vector3(0, 0.975, 0), 0.16 * hip, 0.12, d["boots"]], [Vector3(0, 0.98, 0), 0.169 * hip, 0.126, d["boots"]], [Vector3(0, 1.015, 0), 0.167 * hip, 0.124, d["boots"]], [Vector3(0, 1.02, 0), 0.155 * hip, 0.114, d["boots"]]], 18)
    kit.box(Vector3(0, 0.997, -0.127), Vector3(0.06, 0.046, 0.018), d["accent"], 0.007, Kit.METAL)
    for x: float in [-0.125, 0.125]:
        kit.box(Vector3(x, 0.96, -0.088), Vector3(0.06, 0.075, 0.045), top2, 0.013)
        kit.box(Vector3(x, 0.982, -0.112), Vector3(0.056, 0.022, 0.012), d["accent"], 0.005)
    kit.box(Vector3(0.165, 0.94, 0.03), Vector3(0.045, 0.09, 0.08), top2, 0.014)

    kit.bind = [2, 1.0]
    if "veste" in gear:
        # Col, fermeture, empiècements et bas de veste
        kit.loft([[Vector3(0, 1.455, 0.01), 0.085, 0.08, top2], [Vector3(0, 1.5, 0.018), 0.082, 0.08, top2], [Vector3(0, 1.53, 0.022), 0.09, 0.09, top2], [Vector3(0, 1.525, 0.022), 0.074, 0.074, top2.darkened(0.3)], [Vector3(0, 1.48, 0.015), 0.066, 0.066, top2.darkened(0.3)]], 16, Vector3.RIGHT, Vector3.BACK, Kit.MATTE, false)
        for x: float in [-1.0, 1.0]:
            kit.xf = Transform3D(Basis(Vector3.UP, -x * 0.35) * Basis(Vector3.FORWARD, x * 0.12), Vector3(x * 0.082 * s, 1.345, -0.118))
            kit.box(Vector3.ZERO, Vector3(0.1, 0.12, 0.026), top2, 0.012)
            kit.box(Vector3(0, 0.022, -0.012), Vector3(0.07, 0.01, 0.008), d["accent"], 0.0, Kit.GLOW)
            kit.xf = Transform3D.IDENTITY
        kit.box(Vector3(0, 1.36, -0.13), Vector3(0.014, 0.18, 0.012), d["accent"], 0.004, Kit.METAL)
        kit.bind = [1, 1.0]
        kit.loft([[Vector3(0, 1.05, 0), 0.15 * s, 0.108, top2, [0, 0.4, 1, 0.6]], [Vector3(0, 1.055, 0), 0.158 * s, 0.114, top2, [0, 0.4, 1, 0.6]], [Vector3(0, 1.085, 0), 0.154 * s, 0.111, top2, [1, 1.0]], [Vector3(0, 1.09, 0), 0.142 * s, 0.1, top2, [1, 1.0]]], 18)
    if "plaques" in gear or "armure" in gear:
        var heavy := "armure" in gear
        var plate: Color = top if heavy else top2
        var mat := Kit.METAL if heavy else Kit.MATTE
        if heavy:
            # Cuirasse d'une pièce, cintrée, avec un bord roulé et un chevron de lumière
            kit.loft([[Vector3(0, 1.2, -0.004), 0.152 * s, 0.104, plate, null, 2.5], [Vector3(0, 1.198, -0.005), 0.176 * s, 0.128, plate, null, 2.5], [Vector3(0, 1.212, -0.006), 0.178 * s, 0.13, plate, null, 2.5], [Vector3(0, 1.222, -0.006), 0.17 * s, 0.122, plate, null, 2.5], [Vector3(0, 1.3, -0.013), 0.194 * s, 0.143, plate, null, 2.7], [Vector3(0, 1.365, -0.01), 0.199 * s, 0.14, plate, null, 2.7], [Vector3(0, 1.425, 0.0), 0.186 * s, 0.123, plate, null, 2.4], [Vector3(0, 1.462, 0.005), 0.138 * s, 0.1, plate], [Vector3(0, 1.46, 0.005), 0.12 * s, 0.085, plate]], 24, Vector3.RIGHT, Vector3.BACK, mat, false)
            for x: float in [-1.0, 1.0]:
                kit.tube([Vector3(x * 0.128 * s, 1.41, -0.117), Vector3(x * 0.07 * s, 1.365, -0.151), Vector3(x * 0.022, 1.328, -0.159)], [0.003, 0.0065, 0.004], d["accent"], 6, Kit.GLOW, 0.6)
                kit.tube([Vector3(x * 0.12 * s, 1.375, -0.127), Vector3(x * 0.07 * s, 1.328, -0.152), Vector3(x * 0.012, 1.262, -0.151)], [0.004, 0.011, 0.004], plate.lightened(0.25), 6, mat, 0.6)
            kit.loft([[Vector3(0, 1.285, -0.152), 0.004, 0.004, d["accent"]], [Vector3(0, 1.318, -0.158), 0.02, 0.012, d["accent"]], [Vector3(0, 1.35, -0.153), 0.004, 0.004, d["accent"]]], 6, Vector3.RIGHT, Vector3.BACK, Kit.GLOW)
        for x: float in ([] if heavy else [-1.0, 1.0]):
            kit.xf = Transform3D(Basis(Vector3.UP, -x * 0.42) * Basis(Vector3.RIGHT, -0.12), Vector3(x * 0.082 * s, 1.35, -0.112))
            kit.box(Vector3.ZERO, Vector3(0.15 * s, 0.15, 0.05), plate, 0.022, mat)
            kit.box(Vector3(-x * 0.01, -0.045, -0.024), Vector3(0.09, 0.012, 0.01), d["accent"], 0.0, Kit.GLOW)
            kit.xf = Transform3D.IDENTITY
        if not heavy:
            kit.box(Vector3(0, 1.33, 0.115), Vector3(0.24 * s, 0.2, 0.05), plate, 0.02, mat)
        kit.loft([[Vector3(0, 1.44, 0.006), 0.1, 0.085, plate], [Vector3(0, 1.48, 0.01), 0.086, 0.082, plate], [Vector3(0, 1.515, 0.014), 0.092, 0.09, plate], [Vector3(0, 1.5, 0.014), 0.07, 0.068, plate.darkened(0.4)]], 16, Vector3.RIGHT, Vector3.BACK, mat, false)
        kit.bind = [1, 1.0]
        for k in 3:
            for x: float in [-1.0, 1.0]:
                kit.xf = Transform3D(Basis(Vector3.UP, -x * 0.3), Vector3(x * 0.045 * s, 1.21 - k * 0.048, -0.1 + k * 0.003))
                kit.box(Vector3.ZERO, Vector3(0.075 * s, 0.04, 0.028), top2 if heavy else plate.lightened(0.08), 0.011)
                kit.xf = Transform3D.IDENTITY


static func _arm(kit: Kit, d: Dictionary, gear: Array, side: float) -> void:
    var u := 5 if side < 0.0 else 8
    var f := u + 1
    var h := u + 2
    var x := side * 0.2
    var thick := 0.88 if d["slim"] else 1.05
    var top: Color = d["top"]
    var gloves: Color = d["gloves"]
    var inner := x - side * 0.02
    kit.loft([
        [Vector3(x - side * 0.09, 1.462, 0), 0.03, 0.06, top, [2, 1.0]],
        [Vector3(x - side * 0.055, 1.462, 0), 0.056 * thick, 0.07 * thick, top, [2, 0.7, u, 0.3]],
        [Vector3(x - side * 0.022, 1.45, 0), 0.07 * thick, 0.074 * thick, top, [2, 0.3, u, 0.7]],
        [Vector3(x - side * 0.002, 1.415, 0), 0.067 * thick, 0.071 * thick, top, [u, 1.0]],
        [Vector3(x, 1.36, 0), 0.06 * thick, 0.066 * thick, top, [u, 1.0]],
        [Vector3(x, 1.27, 0), 0.052 * thick, 0.056 * thick, top, [u, 1.0]],
        [Vector3(x, 1.2, 0), 0.046 * thick, 0.049 * thick, top, [u, 0.8, f, 0.2]],
        [Vector3(x, 1.16, 0.003), 0.045 * thick, 0.048 * thick, top, [u, 0.5, f, 0.5]],
        [Vector3(x, 1.12, 0), 0.046 * thick, 0.049 * thick, top, [u, 0.2, f, 0.8]],
        [Vector3(x, 1.07, 0), 0.046 * thick, 0.048 * thick, top, [f, 1.0]],
        [Vector3(x, 1.0, 0), 0.039 * thick, 0.04 * thick, top, [f, 1.0]],
    ], 12)
    # Gant, revers et main refermée
    kit.bind = [f, 1.0]
    kit.loft([[Vector3(x, 1.03, 0), 0.044 * thick, 0.045 * thick, gloves], [Vector3(x, 1.035, 0), 0.051 * thick, 0.052 * thick, gloves], [Vector3(x, 1.005, 0), 0.049 * thick, 0.05 * thick, gloves], [Vector3(x, 0.99, 0), 0.04, 0.04, gloves], [Vector3(x, 0.93, 0), 0.032, 0.036, gloves, [f, 0.5, h, 0.5]], [Vector3(x, 0.9, 0), 0.032, 0.04, gloves, [h, 1.0]]], 12)
    kit.bind = [h, 1.0]
    kit.box(Vector3(x, 0.875, 0), Vector3(0.05, 0.075, 0.084), gloves, 0.017)
    for k in 4:
        var z := -0.031 + k * 0.021
        kit.tube([Vector3(x + side * 0.012, 0.848, z), Vector3(x + side * 0.01, 0.815, z), Vector3(x - side * 0.014, 0.8, z), Vector3(x - side * 0.03, 0.818, z)], [0.0115, 0.0115, 0.011, 0.009], gloves, 6)
    kit.tube([Vector3(x - side * 0.005, 0.89, -0.036), Vector3(x - side * 0.018, 0.865, -0.056), Vector3(x - side * 0.03, 0.84, -0.052)], [0.014, 0.013, 0.01], gloves, 6)

    if "armure" in gear or "plaques" in gear:
        var heavy := "armure" in gear
        var plate: Color = top if heavy else d["top2"]
        var mat := Kit.METAL if heavy else Kit.MATTE
        var big := 1.22 if heavy else 0.95
        # Épaulière : coques emboîtées, bord retroussé et liseré
        kit.bind = [2, 0.4, u, 0.6]
        kit.xf = Transform3D(Basis(Vector3.BACK, -side * (0.36 if heavy else 0.28)), Vector3(x + side * 0.012, 1.44, 0))
        var trim: Color = d["accent"] if heavy else plate.lightened(0.18)
        for q in (3 if heavy else 2):
            var r := (0.108 - q * 0.009) * (1.0 if heavy else 0.86)
            var y := 0.05 - q * 0.037
            kit.loft([[Vector3(0, y + 0.034, 0), 0.012, 0.014, plate], [Vector3(0, y + 0.028, 0), r * 0.55, r * 0.6, plate], [Vector3(0, y + 0.008, 0), r * 0.86, r * 0.92, plate], [Vector3(0, y - 0.024, 0), r * 0.98, r * 1.04, plate], [Vector3(0, y - 0.03, 0), r * 1.05, r * 1.11, plate], [Vector3(0, y - 0.038, 0), r * 1.04, r * 1.1, plate], [Vector3(0, y - 0.036, 0), r * 0.85, r * 0.9, plate.darkened(0.5)]], 18, Vector3.RIGHT, Vector3.BACK, mat, false)
        if heavy:
            kit.box(Vector3(side * 0.045, 0.082, 0), Vector3(0.07, 0.012, 0.022), trim, 0.004, Kit.GLOW)
        kit.xf = Transform3D.IDENTITY
        kit.bind = [f, 1.0]
        kit.box(Vector3(x + side * 0.03, 1.085, 0), Vector3(0.05, 0.13, 0.085), plate, 0.018, mat)
        kit.box(Vector3(x + side * 0.055, 1.085, 0), Vector3(0.006, 0.09, 0.016), d["accent"], 0.0, Kit.GLOW)
    else:
        kit.bind = [u, 1.0]
        kit.loft([[Vector3(x, 1.31, 0), 0.056 * thick, 0.061 * thick, d["top2"]], [Vector3(x, 1.312, 0), 0.063 * thick, 0.068 * thick, d["top2"]], [Vector3(x, 1.272, 0), 0.058 * thick, 0.063 * thick, d["top2"]], [Vector3(x, 1.27, 0), 0.05 * thick, 0.055 * thick, d["top2"]]], 12)
        kit.box(Vector3(inner + side * 0.085 * thick, 1.37, 0), Vector3(0.008, 0.05, 0.05), d["accent"], 0.003, Kit.GLOW)
    kit.xf = Transform3D.IDENTITY


static func _leg(kit: Kit, d: Dictionary, gear: Array, side: float) -> void:
    var t := 11 if side < 0.0 else 14
    var k := t + 1
    var f := t + 2
    var x := side * 0.1
    var w := 0.95 if d["slim"] else 1.05
    var pants: Color = d["pants"]
    var boots: Color = d["boots"]
    kit.loft([
        [Vector3(side * 0.078, 0.95, 0), 0.07 * w, 0.085 * w, pants, [0, 0.7, t, 0.3]],
        [Vector3(side * 0.086, 0.88, 0), 0.086 * w, 0.1 * w, pants, [0, 0.3, t, 0.7]],
        [Vector3(side * 0.094, 0.8, -0.002), 0.085 * w, 0.095 * w, pants, [t, 1.0]],
        [Vector3(side * 0.098, 0.68, -0.004), 0.075 * w, 0.082 * w, pants, [t, 1.0]],
        [Vector3(x, 0.57, -0.004), 0.063 * w, 0.067 * w, pants, [t, 0.85, k, 0.15]],
        [Vector3(x, 0.5, -0.006), 0.058 * w, 0.062 * w, pants, [t, 0.5, k, 0.5]],
        [Vector3(x, 0.44, 0.0), 0.057 * w, 0.061 * w, pants, [t, 0.15, k, 0.85]],
        [Vector3(x, 0.36, 0.008), 0.058 * w, 0.064 * w, pants, [k, 1.0]],
        [Vector3(x, 0.24, 0.006), 0.048 * w, 0.052 * w, pants, [k, 1.0]],
    ], 14)
    # Botte montante
    kit.bind = [k, 1.0]
    kit.loft([
        [Vector3(x, 0.33, 0.006), 0.06, 0.064, boots], [Vector3(x, 0.335, 0.006), 0.069, 0.073, boots],
        [Vector3(x, 0.295, 0.006), 0.067, 0.071, boots], [Vector3(x, 0.28, 0.006), 0.057, 0.062, boots],
        [Vector3(x, 0.18, 0.006), 0.05, 0.055, boots], [Vector3(x, 0.11, 0.006), 0.05, 0.056, boots, [k, 0.5, f, 0.5]],
        [Vector3(x, 0.05, 0.004), 0.05, 0.06, boots, [f, 1.0]],
    ], 14)
    kit.bind = [f, 1.0]
    kit.loft([
        [Vector3(x, 0.05, 0.08), 0.025, 0.02, boots], [Vector3(x, 0.055, 0.066), 0.044, 0.04, boots],
        [Vector3(x, 0.066, 0.0), 0.05, 0.056, boots, null, 2.5], [Vector3(x, 0.058, -0.07), 0.053, 0.046, boots, null, 2.5],
        [Vector3(x, 0.046, -0.135), 0.053, 0.034, boots, null, 2.5], [Vector3(x, 0.036, -0.172), 0.034, 0.02, boots],
    ], 14, Vector3.RIGHT, Vector3.UP)
    var sole := func(half: float, y: float, grow: float, color: Color, mat: int) -> void:
        var rings := []
        for q: Array in [[0.092, 0.014], [0.082, 0.036], [0.05, 0.048], [0.0, 0.046], [-0.06, 0.053], [-0.115, 0.056], [-0.15, 0.047], [-0.172, 0.03], [-0.18, 0.012]]:
            rings.append([Vector3(x, y, q[0] + signf(q[0]) * grow), q[1] + grow, half, color, null, 5.0])
        kit.loft(rings, 12, Vector3.RIGHT, Vector3.UP, mat)
    sole.call(0.014, 0.014, 0.004, boots.darkened(0.62), Kit.MATTE)
    if "plaques" in gear or "armure" in gear:
        sole.call(0.003, 0.03, 0.0035, d["accent"], Kit.GLOW)
    else:
        sole.call(0.004, 0.031, 0.0035, boots.lightened(0.18), Kit.MATTE)
        for q in 3:
            kit.tube([Vector3(x - 0.028, 0.098 - q * 0.013, -0.052 - q * 0.027), Vector3(x, 0.112 - q * 0.013, -0.056 - q * 0.027), Vector3(x + 0.028, 0.098 - q * 0.013, -0.052 - q * 0.027)], [0.004, 0.0045, 0.004], boots.lightened(0.3), 5)
    # Genouillère
    kit.bind = [t, 0.4, k, 0.6]
    var metal := Kit.METAL if "armure" in gear else Kit.MATTE
    var pad: Color = d["top2"]
    kit.loft([[Vector3(x, 0.425, -0.05), 0.018, 0.014, pad, null, 3.0], [Vector3(x, 0.45, -0.056), 0.042, 0.026, pad, null, 3.0], [Vector3(x, 0.495, -0.062), 0.05, 0.03, pad, null, 3.0], [Vector3(x, 0.54, -0.052), 0.044, 0.026, pad, null, 3.0], [Vector3(x, 0.562, -0.044), 0.02, 0.014, pad, null, 3.0]], 14, Vector3.RIGHT, Vector3.BACK, metal)
    kit.loft([[Vector3(x, 0.47, -0.086), 0.022, 0.008, pad.lightened(0.16), null, 3.0], [Vector3(x, 0.522, -0.084), 0.026, 0.008, pad.lightened(0.16), null, 3.0]], 10, Vector3.RIGHT, Vector3.BACK, metal)
    if "armure" in gear:
        kit.bind = [k, 1.0]
        kit.box(Vector3(x, 0.235, -0.052), Vector3(0.085, 0.17, 0.04), d["top"], 0.018, Kit.METAL)
        kit.bind = [t, 1.0]
        kit.box(Vector3(x + side * 0.055, 0.72, 0), Vector3(0.05, 0.19, 0.13), d["top"], 0.02, Kit.METAL)
    elif side > 0.0:
        kit.bind = [t, 1.0]
        kit.box(Vector3(x + 0.07, 0.7, 0.005), Vector3(0.04, 0.12, 0.09), d["top2"], 0.013)
        kit.loft([[Vector3(x - 0.004, 0.76, 0), 0.08 * w, 0.088 * w, boots], [Vector3(x - 0.004, 0.762, 0), 0.092 * w, 0.099 * w, boots], [Vector3(x - 0.004, 0.735, 0), 0.09 * w, 0.097 * w, boots], [Vector3(x - 0.004, 0.733, 0), 0.078 * w, 0.085 * w, boots]], 14)


static func _head(kit: Kit, d: Dictionary, gear: Array) -> void:
    kit.bind = [4, 1.0]
    # Tête légèrement agrandie : plus expressive de loin
    var base := Transform3D(Basis.from_scale(Vector3.ONE * 1.12), Vector3(0, -0.187, 0))
    kit.xf = base
    var skin: Color = d["skin"]
    var hidden := "casque" in gear or "heaume" in gear or "visiere" in gear
    if not hidden:
        var jaw := 0.92 if d["slim"] else 1.0
        kit.loft([
            [Vector3(0, 1.553, -0.03), 0.026 * jaw, 0.026, skin], [Vector3(0, 1.56, -0.026), 0.047 * jaw, 0.05, skin],
            [Vector3(0, 1.585, -0.016), 0.066 * jaw, 0.074, skin], [Vector3(0, 1.62, -0.006), 0.081 * jaw, 0.09, skin],
            [Vector3(0, 1.665, 0.0), 0.091, 0.1, skin], [Vector3(0, 1.71, 0.002), 0.095, 0.103, skin],
            [Vector3(0, 1.76, 0.004), 0.092, 0.1, skin], [Vector3(0, 1.805, 0.006), 0.073, 0.08, skin], [Vector3(0, 1.832, 0.006), 0.036, 0.04, skin],
        ], 20)
        _face(kit, d, skin)
    _hair(kit, d)
    if "masque" in gear:
        kit.loft([[Vector3(0, 1.55, -0.026), 0.052, 0.058, d["top2"]], [Vector3(0, 1.59, -0.016), 0.077, 0.087, d["top2"]], [Vector3(0, 1.63, -0.008), 0.09, 0.104, d["top2"]], [Vector3(0, 1.658, -0.004), 0.095, 0.108, d["top2"]], [Vector3(0, 1.66, -0.004), 0.085, 0.095, d["top2"]]], 18)
        kit.box(Vector3(0, 1.625, -0.112), Vector3(0.05, 0.007, 0.006), d["accent"], 0.0, Kit.GLOW)
    if "casque" in gear or "visiere" in gear:
        var shell: Color = d["top"]
        var dark: Color = d["top2"]
        var glass := Color(0.05, 0.08, 0.14)
        # Coque : menton avancé, nuque basse, sommet fuyant vers l'arrière
        kit.loft([
            [Vector3(0, 1.556, -0.018), 0.06, 0.082, dark], [Vector3(0, 1.566, -0.02), 0.086, 0.112, shell, null, 2.3], [Vector3(0, 1.6, -0.016), 0.108, 0.132, shell, null, 2.4],
            [Vector3(0, 1.65, -0.004), 0.119, 0.139, shell, null, 2.3], [Vector3(0, 1.71, 0.004), 0.124, 0.143, shell], [Vector3(0, 1.765, 0.01), 0.116, 0.136, shell],
            [Vector3(0, 1.81, 0.02), 0.092, 0.112, shell], [Vector3(0, 1.84, 0.032), 0.054, 0.07, shell], [Vector3(0, 1.85, 0.038), 0.014, 0.02, shell]], 26)
        # Visière enveloppante, plus haute sur les côtés pour Vortex
        var low := 1.652 if "casque" in gear else 1.592
        kit.loft([
            [Vector3(0, low, -0.03), 0.09, 0.11, glass], [Vector3(0, low + 0.006, -0.032), 0.111, 0.124, glass, null, 2.3], [Vector3(0, 1.7, -0.032), 0.117, 0.127, glass, null, 2.3],
            [Vector3(0, 1.745, -0.026), 0.112, 0.121, glass, null, 2.2], [Vector3(0, 1.768, -0.016), 0.098, 0.109, glass]], 26, Vector3.RIGHT, Vector3.BACK, Kit.METAL)
        for s: float in [-1.0, 1.0]:
            kit.lathe(Vector3(s * 0.114, 1.688, 0.034), Vector3(s, 0, 0), [[0, 0.04], [0.016, 0.037], [0.02, 0.028], [0.014, 0.02], [0.014, 0.0]], dark, 18, Kit.METAL)
            kit.lathe(Vector3(s * 0.114, 1.688, 0.034), Vector3(s, 0, 0), [[0.017, 0.014], [0.019, 0.0]], d["accent"], 14, Kit.GLOW)
        if "casque" in gear:
            # Volta : crête en éclair, prises d'air, reflet franc sur la visière
            kit.extrude([[-0.07, 1.835], [-0.02, 1.885], [0.03, 1.868], [0.03, 1.89], [0.12, 1.862], [0.18, 1.79], [0.145, 1.74], [0.08, 1.82]], 0.011, dark, 0.004)
            kit.box(Vector3(0, 1.6, -0.146), Vector3(0.07, 0.03, 0.02), dark, 0.008)
            for x: float in [-0.02, 0.0, 0.02]:
                kit.box(Vector3(x, 1.6, -0.157), Vector3(0.009, 0.018, 0.004), d["accent"], 0.0, Kit.GLOW)
            for s: float in [-1.0, 1.0]:
                kit.tube([Vector3(s * 0.114, 1.735, 0.07), Vector3(s * 0.13, 1.775, 0.13), Vector3(s * 0.126, 1.755, 0.15), Vector3(s * 0.125, 1.83, 0.22)], [0.012, 0.014, 0.012, 0.001], dark, 6, Kit.METAL, 0.4)
                kit.tube([Vector3(s * 0.05, 1.655, -0.1445), Vector3(s * 0.082, 1.662, -0.122), Vector3(s * 0.104, 1.68, -0.088)], [0.002, 0.004, 0.002], d["accent"], 6, Kit.GLOW)
            kit.tube([Vector3(-0.075, 1.735, -0.132), Vector3(-0.045, 1.74, -0.147), Vector3(-0.02, 1.738, -0.153)], [0.001, 0.005, 0.001], Color(0.75, 0.88, 1.0), 5, Kit.GLOW, 0.5)
        else:
            # Vortex : deux yeux fendus dans le vide, spirale sur le front
            for s: float in [-1.0, 1.0]:
                kit.tube([Vector3(s * 0.02, 1.682, -0.1595), Vector3(s * 0.05, 1.694, -0.15), Vector3(s * 0.082, 1.712, -0.124)], [0.003, 0.009, 0.001], d["accent"], 7, Kit.GLOW, 0.6)
                kit.tube([Vector3(s * 0.095, 1.6, -0.09), Vector3(s * 0.12, 1.65, -0.045), Vector3(s * 0.128, 1.72, -0.01), Vector3(s * 0.112, 1.8, 0.03), Vector3(s * 0.06, 1.875, 0.1)], [0.008, 0.013, 0.014, 0.011, 0.001], shell.lightened(0.12), 7, Kit.METAL, 0.5)
            var swirl := []
            var thin := []
            for k in 12:
                var a := k * 0.62
                var r := 0.027 - k * 0.0022
                swirl.append(Vector3(cos(a) * r, 1.796 + sin(a) * r, -0.108 + absf(sin(a) * r) * 0.35 + (sin(a) * r) * 0.75))
                thin.append(0.0028)
            kit.tube(swirl, thin, d["accent"], 5, Kit.GLOW)
    if "heaume" in gear:
        var gold: Color = d["top"]
        kit.loft([
            [Vector3(0, 1.553, -0.01), 0.066, 0.086, gold.darkened(0.4)], [Vector3(0, 1.562, -0.012), 0.09, 0.112, gold, null, 2.3], [Vector3(0, 1.62, -0.004), 0.111, 0.13, gold, null, 2.3],
            [Vector3(0, 1.7, 0.004), 0.12, 0.137, gold], [Vector3(0, 1.76, 0.01), 0.112, 0.129, gold], [Vector3(0, 1.81, 0.018), 0.084, 0.1, gold], [Vector3(0, 1.838, 0.024), 0.044, 0.054, gold], [Vector3(0, 1.846, 0.026), 0.01, 0.012, gold]], 26, Vector3.RIGHT, Vector3.BACK, Kit.METAL)
        # Masque : arête centrale, joues galbées, regard de braise
        var pale := gold.lightened(0.22)
        kit.loft([[Vector3(0, 1.545, -0.105), 0.02, 0.012, pale], [Vector3(0, 1.58, -0.126), 0.05, 0.028, pale, null, 2.6], [Vector3(0, 1.635, -0.128), 0.078, 0.034, pale, null, 2.6], [Vector3(0, 1.664, -0.121), 0.088, 0.034, pale, null, 2.6], [Vector3(0, 1.668, -0.115), 0.08, 0.026, gold.darkened(0.3)]], 20, Vector3.RIGHT, Vector3.BACK, Kit.METAL)
        kit.loft([[Vector3(0, 1.668, -0.11), 0.082, 0.028, Color(0.12, 0.03, 0.03)], [Vector3(0, 1.708, -0.108), 0.084, 0.03, Color(0.12, 0.03, 0.03)]], 18)
        for s: float in [-1.0, 1.0]:
            kit.tube([Vector3(s * 0.016, 1.68, -0.1385), Vector3(s * 0.042, 1.687, -0.136), Vector3(s * 0.07, 1.697, -0.122)], [0.003, 0.0085, 0.002], Color(1.0, 0.8, 0.35), 7, Kit.GLOW, 0.6)
            # Arcade qui file en aile vers la tempe
            kit.tube([Vector3(0, 1.704, -0.147), Vector3(s * 0.05, 1.718, -0.142), Vector3(s * 0.098, 1.74, -0.1), Vector3(s * 0.128, 1.775, -0.03), Vector3(s * 0.142, 1.83, 0.05)], [0.012, 0.015, 0.016, 0.015, 0.001], pale, 8, Kit.METAL, 0.6)
            for k in 3:
                kit.box(Vector3(s * (0.022 + k * 0.014), 1.602, -0.154 + k * 0.004), Vector3(0.0055, 0.034 - k * 0.006, 0.006), Color(0.12, 0.03, 0.03), 0.0)
        kit.tube([Vector3(0, 1.72, -0.147), Vector3(0, 1.79, -0.128), Vector3(0, 1.85, -0.03), Vector3(0, 1.8, 0.115)], [0.008, 0.014, 0.014, 0.004], pale, 8, Kit.METAL, 0.8)
        # Couronne solaire
        for k in 7:
            var a := (k - 3) * 0.42
            var dir := Vector3(sin(a), cos(a), 0)
            var tall := 0.15 - absf(k - 3) * 0.018
            kit.tube([Vector3(0, 1.72, 0.03) + dir * 0.11, Vector3(0, 1.72, 0.035) + dir * (0.13 + tall * 0.4), Vector3(0, 1.72, 0.055) + dir * (0.13 + tall)], [0.022, 0.016, 0.002], d["accent"], 7, Kit.GLOW, 0.5, Color(1, 0.85, 0.3))
    if "lunettes" in gear:
        for s: float in [-1.0, 1.0]:
            kit.lathe(Vector3(s * 0.04, 1.757, -0.088), Vector3(0, 0.25, -1).normalized(), [[0, 0.034], [0.028, 0.034], [0.03, 0.028]], Color(0.25, 0.18, 0.12), 16)
            kit.lathe(Vector3(s * 0.04, 1.763, -0.115), Vector3(0, 0.25, -1).normalized(), [[0, 0.029], [0.003, 0.0]], d["accent"], 16, Kit.GLOW)
        kit.loft([[Vector3(0, 1.735, 0.01), 0.104, 0.113, Color(0.2, 0.14, 0.1)], [Vector3(0, 1.737, 0.01), 0.118, 0.128, Color(0.2, 0.14, 0.1)], [Vector3(0, 1.765, 0.01), 0.116, 0.126, Color(0.2, 0.14, 0.1)], [Vector3(0, 1.767, 0.01), 0.1, 0.11, Color(0.2, 0.14, 0.1)]], 18)
    if "couronne" in gear:
        for k in 7:
            var a := (k - 3) * 0.4
            var from := Vector3(sin(a) * 0.112, 1.775 - absf(k - 3) * 0.006, -cos(a) * 0.106)
            var tall := 0.085 - absf(k - 3) * 0.017
            kit.tube([from, from + Vector3(sin(a) * 0.012, tall * 0.4, -cos(a) * 0.01), from + Vector3(sin(a) * 0.03, tall, 0)], [0.011, 0.01, 0.001], d["accent"], 6, Kit.GLOW)
    kit.xf = Transform3D.IDENTITY


# Traits du visage. mood = [sourcils froncés, sourire].
static func _face(kit: Kit, d: Dictionary, skin: Color) -> void:
    var frown: float = d["mood"][0]
    var smile: float = d["mood"][1]
    var warm := skin.lerp(Color(0.85, 0.3, 0.26), 0.07)
    kit.loft([[Vector3(0, 1.688, -0.094), 0.007, 0.007, skin], [Vector3(0, 1.664, -0.103), 0.009, 0.011, skin], [Vector3(0, 1.65, -0.107), 0.0135, 0.0125, warm], [Vector3(0, 1.642, -0.103), 0.012, 0.009, warm.darkened(0.08)], [Vector3(0, 1.638, -0.096), 0.007, 0.004, skin.darkened(0.15)]], 12)
    # Bouche : une ligne souple, coin relevé d'un côté, et une ombre sous la lèvre
    var lip := skin.lerp(Color(0.62, 0.16, 0.18), 0.55).darkened(0.18)
    kit.tube([Vector3(-0.027, 1.6085 + smile * 0.003, -0.0877), Vector3(-0.011, 1.6055, -0.0947), Vector3(0.008, 1.6055, -0.0950), Vector3(0.029, 1.61 + smile * 0.0055, -0.0867)], [0.0014, 0.0034, 0.0034, 0.0014], lip, 6, Kit.MATTE, 0.8)
    kit.tube([Vector3(-0.011, 1.5985, -0.0927), Vector3(0.0, 1.597, -0.0937), Vector3(0.012, 1.5985, -0.0927)], [0.002, 0.0042, 0.002], skin.lerp(lip, 0.3), 6, Kit.MATTE, 0.6)
    for s: float in [-1.0, 1.0]:
        kit.ball(Vector3(s * 0.093, 1.672, 0.01), Vector3(0.012, 0.026, 0.017), skin.darkened(0.05), 10, 8)
        kit.ball(Vector3(s * 0.099, 1.672, 0.006), Vector3(0.007, 0.015, 0.009), warm.darkened(0.2), 8, 6)
        # Yeux en amande : la paupière coupe le haut de l'iris, le regard paraît vivant
        var eye := Vector3(s * 0.0385, 1.684, -0.0865)
        var tilt := Basis(Vector3.UP, -s * 0.34) * Basis(Vector3.BACK, s * 0.1)
        var old := kit.xf
        kit.xf = old * Transform3D(tilt, eye)
        kit.ball(Vector3.ZERO, Vector3(0.0225, 0.0165, 0.0115), Color(0.86, 0.88, 0.93), 16, 10)
        var iris: Color = d["eyes"]
        kit.ball(Vector3(-s * 0.001, -0.0005, -0.0068), Vector3(0.0125, 0.0145, 0.006), iris.darkened(0.45), 14, 8)
        kit.ball(Vector3(-s * 0.001, -0.002, -0.0079), Vector3(0.0102, 0.0115, 0.0056), iris, 14, 8)
        kit.ball(Vector3(-s * 0.001, -0.001, -0.0102), Vector3(0.0056, 0.0068, 0.0038), Color(0.02, 0.02, 0.05), 10, 6)
        kit.ball(Vector3(0.0045, 0.0055, -0.0132), Vector3(0.0027, 0.003, 0.0014), Color.WHITE, 6, 4, Kit.GLOW)
        # Paupières : peau au-dessus, cils
        kit.ball(Vector3(0, 0.0115, 0.0006), Vector3(0.0262, 0.0105, 0.0142), skin.darkened(0.04), 14, 8)
        kit.ball(Vector3(0, -0.0175, 0.002), Vector3(0.0235, 0.0065, 0.0115), skin.darkened(0.03), 12, 6)
        var lash := Color(0.09, 0.05, 0.07) if d["slim"] else skin.darkened(0.55)
        var thick := 0.0034 if d["slim"] else 0.0022
        kit.tube([Vector3(-s * 0.0225, -0.001, -0.007), Vector3(-s * 0.01, 0.0055, -0.0132), Vector3(s * 0.009, 0.006, -0.0128), Vector3(s * 0.0255, 0.0015 + (0.003 if d["slim"] else 0.0), -0.003)], [thick * 0.5, thick, thick, thick * 0.4], lash, 6)
        # Sourcil : plus il est froncé, plus l'intérieur descend
        var brow: Color = (d["hair_color"] as Color).darkened(0.42)
        kit.tube([Vector3(-s * 0.021, 0.0265 - frown * 0.007, -0.0145), Vector3(-s * 0.002, 0.0325 - frown * 0.001, -0.0145), Vector3(s * 0.028, 0.0265 + frown * 0.002, 0.0)], [0.0042, 0.0052, 0.0014], brow, 7, Kit.MATTE, 0.7)
        kit.xf = old
    if d["hair"] == "pics":
        # Une vieille cicatrice qui coupe le sourcil
        kit.tube([Vector3(0.05, 1.728, -0.087), Vector3(0.056, 1.7, -0.0885), Vector3(0.062, 1.655, -0.0815)], [0.001, 0.0022, 0.001], skin.lerp(Color(0.95, 0.72, 0.65), 0.6), 5)
    if d["hair"] == "queue" and d["skin"].v < 0.7:
        for k in 7:
            kit.ball(Vector3(-0.042 + k * 0.014, 1.652 + 0.005 * sin(k * 2.3), -0.0905 - 0.009 * cos((k - 3) * 0.5)), Vector3(0.0017, 0.0017, 0.0017), skin.darkened(0.35), 5, 4)


static func _hair(kit: Kit, d: Dictionary) -> void:
    var color: Color = d["hair_color"]
    var tip := color.lightened(0.28)
    var style: String = d["hair"]
    if style == "aucun":
        return
    if style == "capuche":
        # Capuche ouverte devant : anneaux tournés vers le visage
        var cloth: Color = d["top"]
        kit.loft([
            [Vector3(0, 1.69, 0.15), 0.001, 0.001, cloth], [Vector3(0, 1.69, 0.147), 0.03, 0.04, cloth], [Vector3(0, 1.695, 0.125), 0.08, 0.1, cloth], [Vector3(0, 1.7, 0.06), 0.122, 0.145, cloth],
            [Vector3(0, 1.7, -0.02), 0.13, 0.155, cloth], [Vector3(0, 1.705, -0.095), 0.12, 0.148, cloth], [Vector3(0, 1.712, -0.125), 0.108, 0.135, d["top2"]],
            [Vector3(0, 1.71, -0.115), 0.096, 0.12, cloth.darkened(0.5)], [Vector3(0, 1.7, 0.02), 0.1, 0.12, cloth.darkened(0.5)],
        ], 22, Vector3.RIGHT, Vector3.UP, Kit.MATTE, false)
        kit.ball(Vector3(0, 1.745, 0.02), Vector3(0.1, 0.106, 0.112), color, 18, 12)
        _bangs(kit, color.lightened(0.08), tip)
        return
    kit.ball(Vector3(0, 1.742, 0.022), Vector3(0.112, 0.116, 0.118), color.darkened(0.2), 20, 14)
    match style:
        "pics":
            for k in 22:
                var a := k * 2.4
                var lat := 0.25 + (k / 22.0) * 1.15
                var dir := Vector3(sin(lat) * cos(a), cos(lat), sin(lat) * sin(a))
                if dir.z < -0.55 and dir.y < 0.55:
                    continue
                var from := Vector3(0, 1.742, 0.022) + dir * 0.09
                var length := 0.085 + 0.03 * sin(k * 5.1)
                var mid := from + dir * length * 0.5 + Vector3(0, 0.014, 0)
                kit.tube([from, mid, from + dir * length + Vector3(0, 0.03, -0.018)], [0.036, 0.024, 0.002], color, 7, Kit.MATTE, 0.7, tip)
            for x: float in [-0.06, -0.02, 0.022, 0.062]:
                kit.tube([Vector3(x * 0.8, 1.83, -0.05), Vector3(x * 1.05, 1.852, -0.105), Vector3(x * 1.3 + 0.012, 1.862, -0.148)], [0.034, 0.026, 0.002], color, 8, Kit.MATTE, 0.6, tip)
        "carre":
            # Carré plongeant : deux couches de mèches, plus longues devant
            for k in 17:
                var a := -0.2 + k * (PI + 0.4) / 16.0
                var dir := Vector3(cos(a), 0, sin(a))
                var drop := 0.05 * absf(cos(a)) + 0.012 * sin(k * 4.1)
                kit.tube([Vector3(0, 1.8, 0.01) + dir * 0.07, Vector3(0, 1.735, 0.014) + dir * 0.121, Vector3(0, 1.65, 0.012) + dir * 0.131, Vector3(0, 1.585 - drop, 0.0) + dir * 0.112, Vector3(0, 1.565 - drop, -0.004) + dir * 0.092], [0.022, 0.033, 0.031, 0.019, 0.002], color.darkened(0.28), 9, Kit.MATTE, 0.5, tip)
            for k in 9:
                var a := 0.15 + k * (PI - 0.3) / 8.0
                var dir := Vector3(cos(a), 0, sin(a))
                kit.tube([Vector3(0, 1.848, 0.01) + dir * 0.02, Vector3(0, 1.825, 0.014) + dir * 0.085, Vector3(0, 1.75, 0.014) + dir * 0.128, Vector3(0, 1.69 + 0.01 * sin(k * 3.0), 0.012) + dir * 0.136], [0.014, 0.034, 0.03, 0.002], color.darkened(0.1), 9, Kit.MATTE, 0.5, tip)
            _bangs(kit, color, tip)
        "queue":
            for s: float in [-1.0, 1.0]:
                kit.tube([Vector3(s * 0.07, 1.82, -0.05), Vector3(s * 0.108, 1.745, -0.07), Vector3(s * 0.112, 1.66, -0.058), Vector3(s * 0.098, 1.59, -0.045)], [0.026, 0.021, 0.015, 0.002], color, 7, Kit.MATTE, 0.6, tip)
            _bangs(kit, color, tip)
            kit.loft([[Vector3(0, 1.79, 0.115), 0.03, 0.03, d["accent"]], [Vector3(0, 1.8, 0.142), 0.034, 0.034, d["accent"]]], 12, Vector3.RIGHT, Vector3.UP)
            # Queue de cheval souple, sur deux os
            var rings := []
            var path := [Vector3(0, 1.795, 0.13), Vector3(0, 1.815, 0.18), Vector3(0, 1.77, 0.235), Vector3(0, 1.67, 0.255), Vector3(0, 1.55, 0.245), Vector3(0, 1.43, 0.225), Vector3(0, 1.34, 0.215)]
            var width := [0.026, 0.045, 0.058, 0.06, 0.052, 0.034, 0.004]
            for k in path.size():
                var low := clampf((k - 2) / 2.0, 0.0, 1.0)
                rings.append([path[k], width[k], width[k] * 0.75, color.lerp(tip, k / 6.0), [20, 1.0 - low, 21, low]])
            kit.loft(rings, 12)


static func _bangs(kit: Kit, color: Color, tip: Color) -> void:
    # Frange balayée sur le côté, mèches inégales
    for k in 7:
        var x := -0.084 + k * 0.027
        var low := 1.748 - 0.022 * sin(k * 1.9 + 0.6)
        kit.tube([Vector3(0.03 + x * 0.3, 1.852, -0.01), Vector3(x * 0.88 + 0.008, 1.832, -0.072 + x * x * 3.0), Vector3(x * 1.06 - 0.006, 1.786, -0.108 + x * x * 5.0), Vector3(x * 1.16 - 0.02, low, -0.103 + x * x * 4.0)], [0.018, 0.03, 0.024, 0.0015], color.darkened(0.22), 9, Kit.MATTE, 0.5, tip)


static func _extras(kit: Kit, d: Dictionary, gear: Array) -> void:
    kit.bind = [2, 1.0]
    if "sac" in gear:
        kit.box(Vector3(0, 1.3, 0.165), Vector3(0.24, 0.28, 0.12), d["top2"], 0.035)
        kit.box(Vector3(0, 1.24, 0.235), Vector3(0.18, 0.12, 0.05), d["top2"].lightened(0.12), 0.02)
        kit.box(Vector3(0, 1.38, 0.228), Vector3(0.13, 0.016, 0.01), d["accent"], 0.0, Kit.GLOW)
        kit.loft([[Vector3(-0.15, 1.475, 0.165), 0.02, 0.02, d["boots"]], [Vector3(-0.145, 1.475, 0.165), 0.045, 0.045, d["boots"]], [Vector3(0.145, 1.475, 0.165), 0.045, 0.045, d["boots"]], [Vector3(0.15, 1.475, 0.165), 0.02, 0.02, d["boots"]]], 12, Vector3.UP, Vector3.BACK)
        for s: float in [-1.0, 1.0]:
            kit.tube([Vector3(s * 0.1, 1.45, 0.11), Vector3(s * 0.105, 1.49, 0.02), Vector3(s * 0.11, 1.43, -0.1), Vector3(s * 0.13, 1.27, -0.105), Vector3(s * 0.145, 1.17, 0.0), Vector3(s * 0.12, 1.18, 0.11)], [0.018, 0.018, 0.018, 0.018, 0.018, 0.018], d["boots"], 6, Kit.MATTE, 0.5)
    if "foulard" in gear:
        var cloth: Color = d["accent"] if "sac" in gear else d["top2"]
        kit.loft([[Vector3(0, 1.45, 0.0), 0.09, 0.085, cloth], [Vector3(0, 1.475, -0.004), 0.108, 0.108, cloth], [Vector3(0, 1.51, 0.002), 0.098, 0.1, cloth], [Vector3(0, 1.54, 0.004), 0.07, 0.074, cloth]], 16)
        kit.tube([Vector3(0, 1.485, -0.095), Vector3(0.012, 1.42, -0.135), Vector3(0.0, 1.36, -0.142)], [0.045, 0.035, 0.003], cloth, 8, Kit.MATTE, 0.35)
    if "echarpe" in gear:
        kit.loft([[Vector3(0, 1.45, 0.0), 0.095, 0.09, d["top2"]], [Vector3(0, 1.478, -0.002), 0.118, 0.116, d["top2"]], [Vector3(0, 1.515, 0.002), 0.112, 0.112, d["top2"]], [Vector3(0, 1.55, 0.004), 0.082, 0.086, d["top2"]]], 18)
        for s: float in [-1.0, 1.0]:
            _cloth(kit, d["top2"], d["accent"], s * 0.06, 0.05, 0.05, 1.48)
    if "cape" in gear:
        _cloth(kit, d["top2"], d["accent"], 0.0, 0.16, 0.27, 1.47)
    if "katana" in gear:
        kit.xf = Transform3D(Basis(Vector3.BACK, 0.65), Vector3(0, 1.3, 0.17))
        kit.box(Vector3(0, -0.08, 0), Vector3(0.035, 0.72, 0.022), Color(0.08, 0.07, 0.12), 0.008)
        kit.box(Vector3(0, 0.29, 0), Vector3(0.075, 0.014, 0.05), d["accent"], 0.005, Kit.METAL)
        kit.box(Vector3(0, 0.4, 0), Vector3(0.027, 0.21, 0.022), d["top2"], 0.007)
        for k in 5:
            kit.box(Vector3(0, 0.33 + k * 0.036, 0), Vector3(0.03, 0.006, 0.025), d["accent"], 0.0, Kit.GLOW)
        kit.xf = Transform3D.IDENTITY
    if "eclair" in gear:
        # Volta : éclair dans le dos et batteries aux hanches
        kit.xf = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 1.33, 0.145))
        kit.extrude([[0.035, 0.085], [-0.035, 0.0], [0.0, 0.0], [-0.03, -0.085], [0.045, 0.015], [0.008, 0.015]], 0.008, d["accent"], 0.002, Kit.GLOW)
        kit.xf = Transform3D.IDENTITY
    if "ailerons" in gear:
        # Corail : réservoir de plongée et ailerons
        for s: float in [-1.0, 1.0]:
            kit.lathe(Vector3(s * 0.058, 1.17, 0.165), Vector3.UP, [[0, 0.0], [0.004, 0.034], [0.03, 0.048], [0.23, 0.048], [0.262, 0.03], [0.275, 0.014], [0.3, 0.014], [0.3, 0.0]], d["gloves"], 16, Kit.METAL)
            kit.lathe(Vector3(s * 0.058, 1.33, 0.165), Vector3.UP, [[0, 0.05], [0.018, 0.05]], d["accent"], 16)
            kit.tube([Vector3(s * 0.1, 1.45, 0.11), Vector3(s * 0.105, 1.49, 0.02), Vector3(s * 0.11, 1.43, -0.1), Vector3(s * 0.13, 1.27, -0.11), Vector3(s * 0.145, 1.17, 0.0), Vector3(s * 0.1, 1.2, 0.12)], [0.016, 0.016, 0.016, 0.016, 0.016, 0.016], d["gloves"], 6, Kit.MATTE, 0.5)
            var f := 6 if s < 0.0 else 9
            kit.bind = [f, 1.0]
            kit.extrude([[0.03, 1.13], [0.075, 1.1], [0.12, 1.02], [0.075, 1.045], [0.035, 1.04]], 0.007, d["accent"], 0.003, Kit.MATTE, s * 0.2)
            kit.bind = [2, 1.0]
    if "anneau" in gear:
        # Vortex : un portail brisé tourne autour de ses épaules
        for q in 5:
            var arc := []
            var size := []
            for k in 7:
                var a := q * TAU / 5.0 + k * 0.15 + 0.35
                arc.append(Vector3(cos(a) * 0.31, 1.52 + sin(a) * 0.31, 0.3))
                size.append(0.016 * sin((k + 0.6) / 7.2 * PI) + 0.002)
            kit.tube(arc, size, d["accent"] if q % 2 == 0 else Color(0.45, 0.4, 1.0), 6, Kit.GLOW, 0.5)
    if "pans" in gear:
        # Pans de manteau sur les hanches, qui suivent les cuisses
        for s: float in [-1.0, 1.0]:
            var t := 11 if s < 0.0 else 14
            for q: Array in [[0.115, 0.075, 0.3], [0.165, 0.0, 0.26]]:
                var rings := []
                for k in 6:
                    var h: float = k / 5.0
                    rings.append([Vector3(s * (q[0] + h * 0.03), 0.985 - h * float(q[2]), float(q[1]) * (1.0 + h * 0.5)), 0.062 + h * 0.012 - (0.045 if k == 5 else 0.0), 0.01, (d["top"] as Color).darkened(0.12 * h), [0, 1.0 - h * 0.9, t, h * 0.9], 3.0])
                var ax := Vector3(1, 0, 0) if float(q[1]) > 0.0 else Vector3(0, 0, 1)
                kit.loft(rings, 12, ax, ax.cross(Vector3.UP))
    if "neons" in gear:
        for s: float in [-1.0, 1.0]:
            var t := 11 if s < 0.0 else 14
            kit.bind = [t, 1.0]
            kit.tube([Vector3(s * 0.182, 0.86, -0.03), Vector3(s * 0.18, 0.74, -0.05), Vector3(s * 0.166, 0.6, -0.03)], [0.005, 0.006, 0.004], d["accent"], 6, Kit.GLOW)


# Tissu souple accroché aux trois os de cape : plis creusés, doublure et ourlet découpé.
static func _cloth(kit: Kit, color: Color, edge: Color, x: float, top: float, bottom: float, y: float) -> void:
    var p := kit.part(Kit.MATTE)
    var wide := top > 0.1
    var cols := 18 if wide else 6
    var rows := 14
    for face: float in [-1.0, 1.0]:
        var first := p.v.size()
        var cloth := color if face > 0.0 else color.lerp(edge, 0.25).darkened(0.35)
        for r in rows + 1:
            var t := float(r) / rows
            for c in cols + 1:
                var u := float(c) / cols * 2.0 - 1.0
                # Bas échancré : deux pointes sur les côtés pour la cape, une pour l'écharpe
                var hem := (0.1 * absf(u) + 0.03 * cos(u * PI * 5.0)) if wide else 0.1 * (1.0 - absf(u))
                var h := y - t * (0.9 + hem)
                var fold := cos(u * PI * (2.5 if wide else 1.0)) * (0.004 + 0.024 * t)
                var z := (0.156 if wide else 0.13) + sin(t * 2.2) * 0.045 - u * u * 0.03 * t + fold
                var b := t * 2.6
                var i := mini(int(b), 2)
                var mix := clampf(b - i, 0.0, 1.0) if i < 2 else 0.0
                var tint := cloth.darkened(0.3 * (0.5 - 0.5 * cos(u * PI * (2.5 if wide else 1.0))) * t).lightened(0.07 * t)
                if r == rows or (wide and (c == 0 or c == cols) and r > 1):
                    tint = edge.darkened(0.1)
                kit.vert(p, Vector3(x + u * lerpf(top, bottom, t), h, z + face * 0.006), Vector3.ZERO, tint, [17 + i, 1.0 - mix, 17 + mini(i + 1, 2), mix])
        for r in rows:
            for c in cols:
                var a := first + r * (cols + 1) + c
                kit.quad(p, a, a + 1, a + cols + 2, a + cols + 1, Vector3(0, 0, face))
        kit.smooth(p, first)
