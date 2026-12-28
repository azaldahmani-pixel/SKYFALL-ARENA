extends RefCounted
# Reliques célestes : des objets uniques, portés sur soi, qui donnent un pouvoir.
# On n'en porte qu'une à la fois ; elle ne prend pas de place dans l'inventaire.

const Kit := preload("res://scripts/kit.gd")

# time : durée du pouvoir. wait : attente avant de pouvoir le relancer.
const LIST := {
    "ailes": {"name": "Ailes d'Icare", "power": "ENVOL", "text": "Vole librement 6 secondes. SAUT : un coup d'aile.", "time": 6.0, "wait": 24.0, "color": Color(1.0, 0.8, 0.36)},
    "egide": {"name": "Égide miroir", "power": "REFLET", "text": "Lève un miroir qui arrête les tirs et les renvoie.", "time": 4.0, "wait": 20.0, "color": Color(0.45, 0.88, 1.0)},
    "comete": {"name": "Cœur de comète", "power": "IMPACT", "text": "Bondis dans le ciel et retombe comme un météore.", "time": 3.5, "wait": 18.0, "color": Color(1.0, 0.45, 0.2)},
    "voile": {"name": "Voile du Néant", "power": "DISPARAÎTRE", "text": "Presque invisible et plus rapide, tant que tu ne tires pas.", "time": 6.0, "wait": 22.0, "color": Color(0.68, 0.42, 1.0)},
    "sablier": {"name": "Sablier d'Éon", "power": "REMONTER", "text": "Reviens 4 secondes en arrière, avec ta vie d'alors.", "time": 0.0, "wait": 26.0, "color": Color(0.4, 1.0, 0.75)},
    "etoile": {"name": "Étoile noire", "power": "ATTRACTION", "text": "Lance un astre qui aspire tes adversaires.", "time": 0.0, "wait": 21.0, "color": Color(1.0, 0.42, 0.8)},
}
const ORDER := ["ailes", "egide", "comete", "voile", "sablier", "etoile"]

static var _cache := {}
static var _veil: Shader


static func item(id: String) -> Dictionary:
    return {"type": "relique", "id": id, "rarity": 4}


# Modèle posé au sol, dans une bulle de lumière.
static func mesh_of(id: String) -> ArrayMesh:
    return _mesh("sol_" + id, func(kit: Kit) -> void:
        match id:
            "ailes":
                kit.xf = Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0))
                for s: float in [-1.0, 1.0]:
                    for k in 6:
                        kit.xf = Transform3D(Basis(Vector3.BACK, s * (0.95 - k * 0.3)), Vector3(s * 0.02, -0.02 - k * 0.012, k * 0.006))
                        feather(kit, s, 0.34 - k * 0.028)
                kit.xf = Transform3D.IDENTITY
                kit.ball(Vector3.ZERO, Vector3(0.035, 0.06, 0.035), Color(1.0, 0.9, 0.6), 10, 8, Kit.GLOW)
            "egide":
                kit.xf = Transform3D(Basis.from_scale(Vector3.ONE * 0.8), Vector3.ZERO)
                _shield(kit)
            "comete": _heart(kit)
            "voile": _mask(kit)
            "sablier":
                kit.xf = Transform3D(Basis.from_scale(Vector3.ONE * 1.7), Vector3.ZERO)
                _hourglass(kit)
            "etoile":
                kit.xf = Transform3D(Basis.from_scale(Vector3.ONE * 1.5), Vector3.ZERO)
                _star(kit)
    )


static func _mesh(key: String, maker: Callable) -> ArrayMesh:
    if not _cache.has(key):
        var kit := Kit.new()
        kit.shade = 0.3
        maker.call(kit)
        _cache[key] = kit.commit()
    return _cache[key]


# Plume de lumière et d'or, vers x (side = -1 ou 1).
static func feather(kit: Kit, side: float, length: float) -> void:
    var ivory := Color(0.92, 0.86, 0.74)
    var gold := Color(0.95, 0.62, 0.2)
    var rings := []
    for q: Array in [[0.0, 0.2], [0.12, 0.6], [0.4, 1.0], [0.7, 0.95], [0.88, 0.62], [1.0, 0.06]]:
        var t: float = q[0]
        rings.append([Vector3(side * length * t, -0.05 * length * sin(t * PI), 0), 0.055 * length / 0.34 * float(q[1]), 0.009 * (1.0 - t * 0.6), ivory.lerp(gold, smoothstep(0.45, 1.0, t)), null, 2.0])
    kit.loft(rings, 10, Vector3.UP, Vector3.BACK)
    kit.tube([Vector3.ZERO, Vector3(side * length * 0.5, -0.05 * length, -0.006), Vector3(side * length * 0.96, -0.012 * length, -0.004)], [0.007, 0.0055, 0.001], Color(1.0, 0.82, 0.4), 5, Kit.GLOW)


# Bouclier miroir : disque facetté, rayons et anneau de lumière. Face vers -x.
static func _shield(kit: Kit) -> void:
    var steel := Color(0.62, 0.72, 0.85)
    var cyan := Color(0.45, 0.92, 1.0)
    kit.lathe(Vector3(0.02, 0, 0), Vector3.LEFT, [[0.0, 0.0], [0.0, 0.2], [0.02, 0.265], [0.035, 0.27], [0.045, 0.25], [0.05, 0.21], [0.068, 0.12], [0.075, 0.0]], steel, 8, Kit.METAL)
    kit.lathe(Vector3(0.02, 0, 0), Vector3.LEFT, [[0.047, 0.243], [0.056, 0.236], [0.054, 0.218]], cyan, 24, Kit.GLOW)
    for k in 8:
        var a := k * TAU / 8.0 + PI / 8.0
        var d := Vector3(0, cos(a), sin(a))
        kit.tube([d * 0.2 + Vector3(-0.012, 0, 0), d * 0.29 + Vector3(-0.004, 0, 0), d * (0.36 if k % 2 == 0 else 0.325)], [0.03, 0.026, 0.001], Color(0.85, 0.72, 0.42), 6, Kit.METAL, 0.45)
    kit.loft([[Vector3(-0.045, 0, 0), 0.075, 0.075, steel.darkened(0.4)], [Vector3(-0.07, 0, 0), 0.055, 0.055, cyan], [Vector3(-0.1, 0, 0), 0.004, 0.004, Color.WHITE]], 6, Vector3.UP, Vector3.BACK, Kit.GLOW)


# Cœur de météore : roche fendue, braise au centre.
static func _heart(kit: Kit) -> void:
    kit.ball(Vector3.ZERO, Vector3.ONE * 0.1, Color(1.0, 0.55, 0.16), 14, 10, Kit.GLOW)
    var rock := Color(0.24, 0.17, 0.2)
    for k in 14:
        var y := 1.0 - (k + 0.5) / 7.0
        var a := k * 2.4
        var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
        var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
        kit.xf = Transform3D(Basis(side, d, side.cross(d)), d * 0.088)
        kit.box(Vector3.ZERO, Vector3(0.082, 0.045 + 0.02 * sin(k * 3.1), 0.074), rock.lightened(0.07 * absf(sin(k * 1.7))), 0.02)
    kit.xf = Transform3D.IDENTITY
    for k in 3:
        var a := k * TAU / 3.0
        kit.tube([Vector3(cos(a) * 0.06, -0.06, sin(a) * 0.06), Vector3(cos(a) * 0.1, 0.09, sin(a) * 0.1), Vector3(cos(a + 0.5) * 0.05, 0.25, sin(a + 0.5) * 0.05)], [0.02, 0.03, 0.001], Color(1.0, 0.35, 0.1), 6, Kit.GLOW, 0.6, Color(1.0, 0.85, 0.35))


# Masque du néant : obsidienne fendue d'un seul œil.
static func _mask(kit: Kit) -> void:
    var dark := Color(0.13, 0.09, 0.2)
    var glow := Color(0.75, 0.45, 1.0)
    kit.loft([[Vector3(0, -0.2, 0.02), 0.004, 0.004, dark], [Vector3(0, -0.13, 0.0), 0.06, 0.03, dark], [Vector3(0, -0.02, -0.02), 0.105, 0.045, dark], [Vector3(0, 0.08, -0.015), 0.115, 0.045, dark], [Vector3(0, 0.15, 0.0), 0.08, 0.035, dark], [Vector3(0, 0.18, 0.01), 0.01, 0.01, dark]], 18, Vector3.RIGHT, Vector3.BACK, Kit.METAL)
    kit.loft([[Vector3(0, -0.05, -0.058), 0.001, 0.001, glow], [Vector3(0, 0.03, -0.062), 0.02, 0.01, glow], [Vector3(0, 0.12, -0.05), 0.001, 0.001, glow]], 10, Vector3.RIGHT, Vector3.BACK, Kit.GLOW)
    for s: float in [-1.0, 1.0]:
        for k in 3:
            kit.tube([Vector3(s * 0.095, 0.1 - k * 0.07, 0.0), Vector3(s * (0.16 - k * 0.01), 0.15 - k * 0.075, 0.03), Vector3(s * (0.2 - k * 0.02), 0.24 - k * 0.09, 0.05)], [0.02, 0.016, 0.001], dark.lightened(0.08), 6, Kit.METAL, 0.5)
        kit.tube([Vector3(s * 0.03, -0.09, -0.043), Vector3(s * 0.055, -0.01, -0.055), Vector3(s * 0.075, 0.07, -0.048)], [0.002, 0.005, 0.002], glow, 5, Kit.GLOW)


static func _hourglass(kit: Kit) -> void:
    var gold := Color(0.85, 0.64, 0.28)
    var sand := Color(0.45, 1.0, 0.78)
    for s: float in [-1.0, 1.0]:
        kit.lathe(Vector3(0, s * 0.082, 0), Vector3(0, s, 0), [[-0.004, 0.0], [-0.004, 0.05], [0.004, 0.056], [0.014, 0.056], [0.02, 0.04], [0.024, 0.0]], gold, 14, Kit.METAL)
    kit.lathe(Vector3(0, -0.078, 0), Vector3.UP, [[0.0, 0.0], [0.0, 0.036], [0.03, 0.036], [0.055, 0.02], [0.072, 0.006]], sand, 14, Kit.GLOW)
    kit.lathe(Vector3(0, 0.006, 0), Vector3.UP, [[0.0, 0.006], [0.02, 0.02], [0.034, 0.03], [0.034, 0.0]], sand, 14, Kit.GLOW)
    kit.lathe(Vector3(0, 0.04, 0), Vector3.UP, [[0.0, 0.034], [0.036, 0.037]], Color(0.75, 0.95, 0.95), 14, Kit.METAL)
    for k in 3:
        var a := k * TAU / 3.0
        var d := Vector3(cos(a), 0, sin(a)) * 0.05
        kit.tube([d + Vector3(0, -0.08, 0), d * 1.12, d + Vector3(0, 0.08, 0)], [0.006, 0.005, 0.006], gold, 6, Kit.METAL)


static func _star(kit: Kit) -> void:
    kit.ball(Vector3.ZERO, Vector3.ONE * 0.06, Color(0.02, 0.0, 0.05), 14, 10, Kit.GLOW)
    var tilt := Vector3(0.25, 1.0, 0.18).normalized()
    kit.lathe(Vector3.ZERO, tilt, [[0.0, 0.074, Color(1.0, 0.9, 0.95)], [0.002, 0.095, Color(1.0, 0.45, 0.8)], [0.0, 0.135], [-0.002, 0.095, Color(1.0, 0.45, 0.8)], [0.0, 0.074]], Color(0.55, 0.2, 0.9), 26, Kit.GLOW)
    for k in 3:
        var a := k * TAU / 3.0
        kit.ball(Vector3(cos(a) * 0.15, sin(a * 2.0) * 0.03, sin(a) * 0.15), Vector3.ONE * 0.012, Color(1.0, 0.8, 0.95), 6, 5, Kit.GLOW)


# Matière du Voile : presque rien, un liseré qui ondule.
static func veil(force: float) -> ShaderMaterial:
    if _veil == null:
        _veil = Shader.new()
        _veil.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform float force = 0.1;
void fragment() {
    float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
    float wave = 0.6 + 0.4 * sin(FRAGCOORD.y * 0.05 + TIME * 5.0);
    ALBEDO = mix(vec3(0.42, 0.22, 0.8), vec3(0.85, 0.7, 1.0), rim);
    ALPHA = force * (0.18 + rim * wave * 1.5);
}
"""
    var mat := ShaderMaterial.new()
    mat.shader = _veil
    mat.set_shader_parameter("force", force)
    return mat
