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
    "nova": {"name": "Nova", "rarity": 0, "price": 0, "text": "Pilote d'élite de l'île céleste.", "slim": true, "skin": Color(0.96, 0.76, 0.64), "hair": "carre", "hair_color": Color(0.1, 0.72, 0.9), "top": Color(0.93, 0.95, 0.99), "top2": Color(0.12, 0.32, 0.72), "pants": Color(0.12, 0.16, 0.3), "boots": Color(0.92, 0.94, 0.98), "gloves": Color(0.12, 0.32, 0.72), "accent": Color(0.2, 0.9, 1.0), "gear": ["veste", "sac"]},
    "kael": {"name": "Kael", "rarity": 0, "price": 0, "text": "Explorateur des ruines, toujours prêt.", "slim": false, "skin": Color(0.78, 0.54, 0.38), "hair": "pics", "hair_color": Color(0.3, 0.17, 0.1), "top": Color(0.17, 0.55, 0.4), "top2": Color(0.95, 0.62, 0.18), "pants": Color(0.42, 0.36, 0.27), "boots": Color(0.32, 0.2, 0.13), "gloves": Color(0.24, 0.16, 0.12), "accent": Color(1.0, 0.72, 0.2), "gear": ["veste", "lunettes", "sac", "foulard"]},
    "volta": {"name": "Volta", "rarity": 1, "price": 400, "text": "Plus rapide que la foudre.", "slim": true, "skin": Color(0.9, 0.7, 0.55), "hair": "aucun", "hair_color": Color.BLACK, "top": Color(1.0, 0.78, 0.08), "top2": Color(0.1, 0.1, 0.13), "pants": Color(0.12, 0.12, 0.16), "boots": Color(1.0, 0.78, 0.08), "gloves": Color(0.1, 0.1, 0.13), "accent": Color(0.4, 0.95, 1.0), "gear": ["casque", "plaques"]},
    "corail": {"name": "Corail", "rarity": 1, "price": 400, "text": "Reine des plages et du lac Miroir.", "slim": true, "skin": Color(0.55, 0.35, 0.25), "hair": "queue", "hair_color": Color(1.0, 0.4, 0.45), "top": Color(1.0, 0.45, 0.4), "top2": Color(0.98, 0.93, 0.85), "pants": Color(0.12, 0.55, 0.6), "boots": Color(0.98, 0.93, 0.85), "gloves": Color(0.12, 0.55, 0.6), "accent": Color(1.0, 0.85, 0.4), "gear": ["veste", "foulard"]},
    "kage": {"name": "Kage", "rarity": 2, "price": 900, "text": "On ne le voit qu'une fois.", "slim": false, "skin": Color(0.88, 0.68, 0.54), "hair": "capuche", "hair_color": Color(0.1, 0.09, 0.16), "top": Color(0.13, 0.11, 0.2), "top2": Color(0.42, 0.18, 0.75), "pants": Color(0.1, 0.09, 0.15), "boots": Color(0.2, 0.16, 0.3), "gloves": Color(0.2, 0.16, 0.3), "accent": Color(0.85, 0.35, 1.0), "gear": ["masque", "echarpe", "katana", "plaques"]},
    "aurora": {"name": "Aurora", "rarity": 2, "price": 900, "text": "Gardienne des cristaux de glace.", "slim": true, "skin": Color(0.98, 0.84, 0.78), "hair": "queue", "hair_color": Color(0.88, 0.9, 1.0), "top": Color(0.72, 0.86, 1.0), "top2": Color(0.35, 0.42, 0.85), "pants": Color(0.9, 0.94, 1.0), "boots": Color(0.35, 0.42, 0.85), "gloves": Color(0.35, 0.42, 0.85), "accent": Color(0.55, 0.9, 1.0), "gear": ["armure", "couronne", "cape"]},
    "solaris": {"name": "Solaris", "rarity": 3, "price": 1600, "text": "Le titan qui porte le soleil.", "slim": false, "skin": Color(0.6, 0.4, 0.28), "hair": "aucun", "hair_color": Color.BLACK, "top": Color(0.98, 0.72, 0.2), "top2": Color(0.45, 0.08, 0.12), "pants": Color(0.25, 0.08, 0.12), "boots": Color(0.98, 0.72, 0.2), "gloves": Color(0.98, 0.72, 0.2), "accent": Color(1.0, 0.45, 0.12), "gear": ["heaume", "armure", "cape"]},
    "vortex": {"name": "Vortex", "rarity": 3, "price": 1600, "text": "Venu de l'autre côté du portail.", "slim": false, "skin": Color(0.35, 0.3, 0.6), "hair": "aucun", "hair_color": Color.BLACK, "top": Color(0.12, 0.14, 0.28), "top2": Color(0.05, 0.05, 0.12), "pants": Color(0.08, 0.09, 0.18), "boots": Color(0.2, 0.24, 0.5), "gloves": Color(0.2, 0.24, 0.5), "accent": Color(0.2, 1.0, 0.85), "gear": ["casque", "armure", "cape", "neons"]},
}

static var _cache := {}


static func mesh_of(id: String) -> ArrayMesh:
    if not _cache.has(id):
        _cache[id] = _build(LIST[id])
    return _cache[id]


static func _build(d: Dictionary) -> ArrayMesh:
    var kit := Kit.new()
    kit.skinned = true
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
    var neck: Color = top2 if "casque" in gear or "heaume" in gear else d["skin"]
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
        for x: float in [-1.0, 1.0]:
            kit.xf = Transform3D(Basis(Vector3.UP, -x * 0.42) * Basis(Vector3.RIGHT, -0.12), Vector3(x * 0.082 * s, 1.35, -0.112))
            kit.box(Vector3.ZERO, Vector3(0.15 * s, 0.15, 0.05), plate, 0.022, mat)
            kit.box(Vector3(-x * 0.01, -0.045, -0.024), Vector3(0.09, 0.012, 0.01), d["accent"], 0.0, Kit.GLOW)
            kit.xf = Transform3D.IDENTITY
        kit.ball(Vector3(0, 1.325, -0.142), Vector3(0.026, 0.03, 0.014), d["accent"], 12, 8, Kit.GLOW)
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
        [Vector3(x - side * 0.045, 1.475, 0), 0.03, 0.04, top, [2, 0.6, u, 0.4]],
        [Vector3(x - side * 0.02, 1.468, 0), 0.056 * thick, 0.06 * thick, top, [2, 0.35, u, 0.65]],
        [Vector3(x - side * 0.004, 1.43, 0), 0.066 * thick, 0.07 * thick, top, [u, 1.0]],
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
        kit.bind = [2, 0.35, u, 0.65]
        kit.ball(Vector3(x + side * 0.012, 1.465, 0), Vector3(0.09, 0.07, 0.095) * big, plate, 14, 10, mat)
        if heavy:
            kit.ball(Vector3(x + side * 0.04, 1.42, 0), Vector3(0.082, 0.06, 0.1), plate.darkened(0.15), 14, 10, mat)
            kit.box(Vector3(x + side * 0.112, 1.475, 0), Vector3(0.016, 0.02, 0.09), d["accent"], 0.0, Kit.GLOW)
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
    kit.box(Vector3(x, 0.013, -0.045), Vector3(0.112, 0.028, 0.26), boots.darkened(0.6), 0.011)
    kit.box(Vector3(x, 0.034, -0.045), Vector3(0.115, 0.007, 0.25), d["accent"], 0.0, Kit.GLOW)
    # Genouillère
    kit.bind = [t, 0.4, k, 0.6]
    var metal := Kit.METAL if "armure" in gear else Kit.MATTE
    kit.ball(Vector3(x, 0.495, -0.052), Vector3(0.048, 0.062, 0.03), d["top2"], 12, 8, metal)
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
    var hidden := "casque" in gear or "heaume" in gear
    if not hidden:
        var jaw := 0.92 if d["slim"] else 1.0
        kit.loft([
            [Vector3(0, 1.553, -0.03), 0.026 * jaw, 0.026, skin], [Vector3(0, 1.56, -0.026), 0.047 * jaw, 0.05, skin],
            [Vector3(0, 1.585, -0.016), 0.066 * jaw, 0.074, skin], [Vector3(0, 1.62, -0.006), 0.081 * jaw, 0.09, skin],
            [Vector3(0, 1.665, 0.0), 0.091, 0.1, skin], [Vector3(0, 1.71, 0.002), 0.095, 0.103, skin],
            [Vector3(0, 1.76, 0.004), 0.092, 0.1, skin], [Vector3(0, 1.805, 0.006), 0.073, 0.08, skin], [Vector3(0, 1.832, 0.006), 0.036, 0.04, skin],
        ], 20)
        # Nez, bouche, oreilles
        kit.loft([[Vector3(0, 1.69, -0.096), 0.008, 0.008, skin], [Vector3(0, 1.66, -0.105), 0.012, 0.013, skin.darkened(0.03)], [Vector3(0, 1.643, -0.106), 0.015, 0.013, skin.darkened(0.06)], [Vector3(0, 1.635, -0.098), 0.01, 0.007, skin.darkened(0.12)]], 10)
        kit.ball(Vector3(0, 1.607, -0.0885), Vector3(0.023, 0.0055, 0.008), skin.lerp(Color(0.75, 0.25, 0.28), 0.55), 12, 6)
        kit.ball(Vector3(0, 1.607, -0.092), Vector3(0.019, 0.0014, 0.0065), Color(0.3, 0.1, 0.1), 10, 4)
        for s: float in [-1.0, 1.0]:
            kit.ball(Vector3(s * 0.094, 1.672, 0.008), Vector3(0.012, 0.026, 0.017), skin.darkened(0.06), 10, 8)
            # Yeux : blanc, iris, pupille, reflet, paupière et sourcil
            var eye := Vector3(s * 0.037, 1.686, -0.0885)
            kit.ball(eye, Vector3(0.0215, 0.016, 0.011), Color(0.98, 0.98, 1.0), 14, 8)
            kit.ball(eye + Vector3(-s * 0.002, 0, -0.0062), Vector3(0.0118, 0.0135, 0.0062), d["accent"].darkened(0.25), 12, 8)
            kit.ball(eye + Vector3(-s * 0.002, 0, -0.0092), Vector3(0.0062, 0.0075, 0.0042), Color(0.03, 0.03, 0.06), 10, 6)
            kit.ball(eye + Vector3(0.004, 0.005, -0.0125), Vector3(0.0028, 0.0028, 0.0014), Color.WHITE, 6, 4, Kit.GLOW)
            kit.tube([eye + Vector3(-s * 0.021, 0.004, -0.004), eye + Vector3(-s * 0.008, 0.0165, -0.009), eye + Vector3(s * 0.01, 0.0165, -0.007), eye + Vector3(s * 0.025, 0.006, 0.003)], [0.0025, 0.0045, 0.0045, 0.0025], Color(0.12, 0.07, 0.08) if d["slim"] else skin.darkened(0.35), 6)
            var brow: Color = d["hair_color"].darkened(0.35)
            kit.tube([eye + Vector3(-s * 0.02, 0.03, -0.012), eye + Vector3(s * 0.004, 0.037, -0.009), eye + Vector3(s * 0.027, 0.029, 0.003)], [0.0045, 0.0055, 0.0025], brow, 6)
    _hair(kit, d)
    if "masque" in gear:
        kit.loft([[Vector3(0, 1.55, -0.026), 0.052, 0.058, d["top2"]], [Vector3(0, 1.59, -0.016), 0.077, 0.087, d["top2"]], [Vector3(0, 1.63, -0.008), 0.09, 0.104, d["top2"]], [Vector3(0, 1.658, -0.004), 0.095, 0.108, d["top2"]], [Vector3(0, 1.66, -0.004), 0.085, 0.095, d["top2"]]], 18)
        kit.box(Vector3(0, 1.625, -0.112), Vector3(0.05, 0.007, 0.006), d["accent"], 0.0, Kit.GLOW)
    if "casque" in gear:
        kit.ball(Vector3(0, 1.7, 0.006), Vector3(0.128, 0.146, 0.142), d["top"], 22, 14)
        kit.ball(Vector3(0, 1.692, -0.034), Vector3(0.108, 0.072, 0.114), Color(0.03, 0.05, 0.1), 22, 12, Kit.METAL)
        kit.loft([[Vector3(0, 1.575, -0.01), 0.075, 0.09, d["top2"]], [Vector3(0, 1.6, -0.022), 0.105, 0.125, d["top2"]], [Vector3(0, 1.628, -0.024), 0.112, 0.128, d["top2"]], [Vector3(0, 1.64, -0.018), 0.095, 0.11, d["top2"]]], 18)
        kit.box(Vector3(0, 1.835, 0.0), Vector3(0.035, 0.03, 0.19), d["top2"], 0.012)
        for s: float in [-1.0, 1.0]:
            kit.lathe(Vector3(s * 0.112, 1.69, 0.03), Vector3(s, 0, 0), [[0, 0.045], [0.022, 0.04], [0.026, 0.026], [0.026, 0.0]], d["top2"], 16, Kit.METAL)
            kit.lathe(Vector3(s * 0.112, 1.69, 0.03), Vector3(s, 0, 0), [[0.027, 0.02], [0.029, 0.0]], d["accent"], 14, Kit.GLOW)
            kit.tube([Vector3(s * 0.03, 1.722, -0.144), Vector3(s * 0.062, 1.713, -0.126), Vector3(s * 0.086, 1.692, -0.1)], [0.004, 0.004, 0.003], d["accent"], 6, Kit.GLOW)
    if "heaume" in gear:
        var gold: Color = d["top"]
        kit.ball(Vector3(0, 1.7, 0.006), Vector3(0.118, 0.145, 0.133), gold, 22, 14, Kit.METAL)
        kit.box(Vector3(0, 1.692, -0.128), Vector3(0.15, 0.024, 0.036), d["accent"], 0.0, Kit.GLOW)
        kit.box(Vector3(0, 1.632, -0.125), Vector3(0.02, 0.1, 0.03), d["accent"], 0.0, Kit.GLOW)
        for s: float in [-1.0, 1.0]:
            kit.xf = base * Transform3D(Basis(Vector3.UP, -s * 0.5), Vector3(s * 0.06, 1.625, -0.105))
            kit.box(Vector3.ZERO, Vector3(0.085, 0.1, 0.035), gold, 0.014, Kit.METAL)
            kit.xf = base * Transform3D(Basis(Vector3.UP, -s * 0.4), Vector3(s * 0.055, 1.745, -0.115))
            kit.box(Vector3.ZERO, Vector3(0.1, 0.05, 0.035), gold, 0.014, Kit.METAL)
            kit.xf = base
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
            [Vector3(0, 1.69, 0.145), 0.03, 0.04, cloth], [Vector3(0, 1.695, 0.125), 0.08, 0.1, cloth], [Vector3(0, 1.7, 0.06), 0.122, 0.145, cloth],
            [Vector3(0, 1.7, -0.02), 0.13, 0.155, cloth], [Vector3(0, 1.705, -0.095), 0.12, 0.148, cloth], [Vector3(0, 1.712, -0.125), 0.108, 0.135, d["top2"]],
            [Vector3(0, 1.71, -0.115), 0.096, 0.12, cloth.darkened(0.5)], [Vector3(0, 1.7, 0.02), 0.1, 0.12, cloth.darkened(0.5)],
        ], 22, Vector3.RIGHT, Vector3.UP, Kit.MATTE, false)
        kit.ball(Vector3(0, 1.745, 0.02), Vector3(0.1, 0.106, 0.112), color, 18, 12)
        _bangs(kit, color.lightened(0.08), tip)
        return
    kit.ball(Vector3(0, 1.742, 0.022), Vector3(0.112, 0.116, 0.118), color, 20, 14)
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
            for x: float in [-0.055, -0.018, 0.022, 0.06]:
                kit.tube([Vector3(x * 0.8, 1.83, -0.05), Vector3(x, 1.808, -0.108), Vector3(x * 1.25 + 0.012, 1.755, -0.118)], [0.03, 0.024, 0.002], color, 7, Kit.MATTE, 0.6, tip)
        "carre":
            for k in 15:
                var a := -0.12 + k * (PI + 0.24) / 14.0
                var dir := Vector3(cos(a), 0, sin(a))
                kit.tube([Vector3(0, 1.79, 0.01) + dir * 0.075, Vector3(0, 1.72, 0.012) + dir * 0.122, Vector3(0, 1.63, 0.012) + dir * 0.128, Vector3(0, 1.562, 0.004) + dir * 0.105], [0.026, 0.031, 0.027, 0.006], color, 7, Kit.MATTE, 0.55, tip)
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
    for k in 6:
        var x := -0.075 + k * 0.03
        kit.tube([Vector3(0.02 + x * 0.3, 1.853, -0.03), Vector3(x, 1.818, -0.096), Vector3(x * 1.2 - 0.012, 1.765, -0.114), Vector3(x * 1.25 - 0.022, 1.733, -0.104)], [0.022, 0.026, 0.019, 0.002], color, 7, Kit.MATTE, 0.55, tip)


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
    if "neons" in gear:
        for s: float in [-1.0, 1.0]:
            var t := 11 if s < 0.0 else 14
            kit.bind = [t, 1.0]
            kit.tube([Vector3(s * 0.182, 0.86, -0.03), Vector3(s * 0.18, 0.74, -0.05), Vector3(s * 0.166, 0.6, -0.03)], [0.005, 0.006, 0.004], d["accent"], 6, Kit.GLOW)


# Tissu souple accroché aux trois os de cape, avec un liseré lumineux.
static func _cloth(kit: Kit, color: Color, edge: Color, x: float, top: float, bottom: float, y: float) -> void:
    var rings := []
    var trim := []
    for k in 9:
        var t := k / 8.0
        var h := y - t * 0.98
        var z := 0.115 + sin(t * 2.2) * 0.075
        var b := t * 2.6
        var i := mini(int(b), 2)
        var mix := clampf(b - i, 0.0, 1.0) if i < 2 else 0.0
        var binding := [17 + i, 1.0 - mix, 17 + mini(i + 1, 2), mix]
        var half := lerpf(top, bottom, t)
        rings.append([Vector3(x, h, z), half, 0.012 + 0.012 * sin(t * PI), color.lerp(color.lightened(0.12), t), binding, 3.0])
        if k >= 7:
            trim.append([Vector3(x, h - 0.012, z), half * 1.005, 0.02, edge, binding, 3.0])
    kit.loft(rings, 18)
    kit.loft(trim, 18, Vector3.RIGHT, Vector3.BACK, Kit.GLOW)
