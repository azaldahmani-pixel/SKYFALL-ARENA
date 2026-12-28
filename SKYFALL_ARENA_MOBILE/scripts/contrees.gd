extends RefCounted
# Les contrées de la grande carte : chacune a sa matière, ses monuments et sa façon de jouer.
# « i » est l'île (island.gd).

const Kit := preload("res://scripts/kit.gd")
const CYAN := Color(0.25, 0.9, 1.0)
const PINK := Color(1.0, 0.35, 0.75)
const GOLD := Color(1.0, 0.78, 0.25)
const LAVA := Color(1.0, 0.42, 0.1)
const BASALT := Color(0.24, 0.2, 0.25)
const IRON := Color(0.3, 0.29, 0.34)
const FROST := Color(0.8, 0.92, 1.0)
const BONE := Color(0.9, 0.87, 0.78)


static func on_ground(i: Node3D, x: float, z: float, angle := 0.0, up := 0.0) -> void:
    i.place(x, i.ground(x, z) + up, z, angle)


# Poutre pleine entre deux points du repère courant.
static func beam(i: Node3D, a: Vector3, b: Vector3, wide: float) -> void:
    var way := (b - a).normalized()
    var side := Vector3.RIGHT if absf(way.y) > 0.95 else Vector3.UP
    i._solid(Transform3D(Basis.looking_at(way, side), (a + b) / 2.0), Vector3(wide, wide, a.distance_to(b)))


# Tube visible et solide.
static func limb(i: Node3D, path: Array, radii: Array, color: Color, mat := Kit.MATTE, seg := 9, solid := true) -> void:
    i._kit().tube(path, radii, color, seg, mat)
    if solid:
        for k in path.size() - 1:
            beam(i, path[k], path[k + 1], minf(radii[k], radii[k + 1]) * 1.7 + 0.15)


# Rocher plat : socle praticable, dessous taillé en pointe.
static func rock(i: Node3D, r: float, deep: float, top: Color, side: Color, seg := 9) -> void:
    var kit: Kit = i._kit()
    kit.loft([[Vector3(0, -deep, 0), 0.05, 0.05, side.darkened(0.25)], [Vector3(r * 0.1, -deep * 0.62, 0), r * 0.42, r * 0.36, side.darkened(0.12)], [Vector3(0, -deep * 0.26, r * 0.05), r * 0.84, r * 0.8, side],
        [Vector3(0, -0.22, 0), r, r, top.darkened(0.2)], [Vector3.ZERO, r * 0.93, r * 0.93, top], [Vector3(0, 0.015, 0), r * 0.45, r * 0.45, top.lightened(0.08)]], seg)
    i._pillar(Vector3(0, -0.5, 0), r * 0.93, 1.0)
    if deep > 2.0:
        i._pillar(Vector3(0, -deep * 0.38, 0), r * 0.55, deep * 0.5)


# Sanctuaire : c'est là que reposent les reliques.
static func shrine(i: Node3D, tint: Color, stone: Color) -> void:
    var kit: Kit = i._kit()
    kit.lathe(Vector3(0, -0.6, 0), Vector3.UP, [[0, 2.7], [0.75, 2.7], [0.8, 2.6], [0.8, 2.15], [0.95, 2.05], [0.95, 0.0]], stone, 28)
    i._pillar(Vector3(0, -0.13, 0), 2.7, 0.66)
    i._pillar(Vector3(0, 0.1, 0), 2.1, 0.5)
    kit.lathe(Vector3(0, 0.355, 0), Vector3.UP, [[0, 1.75], [0.015, 1.7], [0.015, 1.55], [0.0, 1.5]], tint, 28, Kit.GLOW)
    kit.lathe(Vector3(0, 0.355, 0), Vector3.UP, [[0, 0.8], [0.015, 0.77], [0.015, 0.68], [0.0, 0.65]], tint, 24, Kit.GLOW)
    for k in 4:
        var a := k * TAU / 4.0 + PI / 4.0
        var d := Vector3(cos(a), 0, sin(a))
        kit.tube([d * 2.35, d * 2.5 + Vector3(0, 1.2, 0), d * 2.05 + Vector3(0, 2.3, 0), d * 1.35 + Vector3(0, 2.75, 0)], [0.26, 0.2, 0.15, 0.03], stone.darkened(0.12), 7)
        kit.ball(d * 2.42 + Vector3(0, 1.35, 0), Vector3(0.1, 0.2, 0.1), tint, 6, 4, Kit.GLOW)
        i._pillar(d * 2.4 + Vector3(0, 1.0, 0), 0.24, 2.0)
        for q in 3:
            kit.box(Vector3(cos(a + 0.45 + q * 0.34) * 1.2, 0.362, sin(a + 0.45 + q * 0.34) * 1.2), Vector3(0.09, 0.02, 0.3 if q == 1 else 0.18), tint, 0.0, Kit.GLOW)
    i.relic_spots.append(i._at * Vector3(0, 0.37, 0))


# Pose un bâtiment plat au niveau du terrain le plus haut sous son emprise.
static func seat(i: Node3D, x: float, z: float, angle: float, wide: float, deep: float) -> void:
    var turn := Transform3D(Basis(Vector3.UP, angle), Vector3(x, 0, z))
    var high := -9.0
    for q: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
        var p := turn * Vector3(q.x * wide / 2.0, 0, q.y * deep / 2.0)
        high = maxf(high, i.ground(p.x, p.z))
    i.place(x, high, z, angle)


# Marches qui descendent d'un seuil (vers +z si way vaut 1, vers -z si -1) et s'enfoncent dans la pente.
static func steps(i: Node3D, from: Vector3, way: float, wide: float, color: Color) -> void:
    for k in 9:
        var local := from + Vector3(0, -0.3 * k - 0.45, way * (0.3 + k * 0.55))
        var spot: Vector3 = i._at * (local + Vector3(0, 0.45, 0))
        if spot.y < i.ground(spot.x, spot.z) - 0.35:
            break
        i.block(local, Vector3(wide, 0.9, 0.62), color.darkened(0.05 * (k % 2)), true, 0.03)


# Butin et coffres posés à même la pente.
static func loot_low(i: Node3D, local: Vector3) -> void:
    var p: Vector3 = i._at * local
    i._loot(i._at.affine_inverse() * Vector3(p.x, i.ground(p.x, p.z) + 0.05, p.z))


static func chest_low(i: Node3D, local: Vector3, angle := 0.0) -> void:
    var p: Vector3 = i._at * local
    i._chest(i._at.affine_inverse() * Vector3(p.x, i.ground(p.x, p.z), p.z), angle)


# Colonne de vent posée au sol, qui monte jusqu'à l'altitude « top ».
static func updraft(i: Node3D, spot: Vector3, top: float) -> void:
    var keep: Transform3D = i._at
    on_ground(i, spot.x, spot.z, 0.0, 0.05)
    i._lift(Vector3.ZERO, top - i._at.origin.y)
    i._at = keep


# Petite maison ronde en blocs : igloo, hutte de terre, cabane d'astronome.
static func dome(i: Node3D, x: float, z: float, angle: float, r: float, wall: Color, seam: Color, chest := true) -> void:
    var base: float = i.ground(x, z)
    for k in 8:
        var q := Vector2.from_angle(k * TAU / 8.0) * r
        base = maxf(base, i.ground(x + q.x, z + q.y) - 0.25)
    i._homes.append(Vector3(x, z, r + 1.6))
    i.place(x, base + 0.08, z, angle)
    var kit: Kit = i._kit()
    i.block(Vector3(0, -1.0, 0), Vector3(r * 1.5, 2.0, r * 1.5), seam.darkened(0.2))
    kit.lathe(Vector3(0, -2.0, 0), Vector3.UP, [[0, r + 0.4], [2.0, r + 0.35], [2.0, 0.0]], seam.darkened(0.1), 24)
    i._pillar(Vector3(0, -1.0, 0), r + 0.3, 2.0)
    var n := 14
    for row in 5:
        var tilt := row * 0.29 + 0.1
        var high := r * 0.3
        var c := Vector2(cos(tilt), sin(tilt) * 1.05) * r
        for k in n:
            var a := (k + (0.5 if row % 2 else 0.0)) * TAU / n
            # La porte s'ouvre vers +z
            if row < 3 and absf(wrapf(a - PI / 2.0, -PI, PI)) < 0.4:
                continue
            var d := Vector3(cos(a), 0, sin(a))
            var way := (Vector3(-d.x * sin(tilt), cos(tilt), -d.z * sin(tilt))).normalized()
            var out := (d * cos(tilt) + Vector3(0, sin(tilt), 0)).normalized()
            var local := Transform3D(Basis(way.cross(out).normalized(), way, out), d * c.x + Vector3(0, c.y, 0))
            var size := Vector3(TAU * (c.x + 0.2) / n * 0.98, high * 1.03, 0.36)
            kit.xf = i._at * local
            kit.box(Vector3.ZERO, size, wall.lerp(seam, 0.25 * float((k * 3 + row * 5) % 4) / 3.0), 0.05)
            i._solid(local, size)
    kit.xf = i._at
    kit.lathe(Vector3(0, r * 1.0, 0), Vector3.UP, [[-0.06, r * 0.36], [0.06, r * 0.3], [0.12, 0.0]], wall, 14)
    i._pillar(Vector3(0, r * 1.02, 0), r * 0.36, 0.2)
    # Porche
    for s: float in [-1.0, 1.0]:
        i.block(Vector3(s * 1.05, 1.05, r + 0.35), Vector3(0.35, 2.1, 1.5), wall.lerp(seam, 0.3), true, 0.06)
    i.block(Vector3(0, 2.25, r + 0.35), Vector3(2.5, 0.35, 1.6), wall, true, 0.08)
    i.kit_lamp(Vector3(1.05, 1.75, r + 1.15))
    i.block(Vector3(0, -0.3, r + 1.5), Vector3(2.2, 0.5, 1.4), seam.darkened(0.15), true, 0.04)
    steps(i, Vector3(0, -0.25, r + 2.2), 1.0, 2.2, seam.darkened(0.15))
    i._kit().lathe(Vector3(0, 0.0, 0), Vector3.UP, [[0, r * 0.6], [0.03, r * 0.57], [0.03, 0.0]], Color(0.65, 0.3, 0.32), 20)
    if chest:
        i._chest(Vector3(-r * 0.35, 0.03, -r * 0.45), 0.4)
    i._loot(Vector3(r * 0.4, 0.03, -r * 0.2))


static func tent(i: Node3D, x: float, z: float, angle: float, cloth: Color) -> void:
    on_ground(i, x, z, angle)
    var kit: Kit = i._kit()
    for s: float in [-1.0, 1.0]:
        var local := Transform3D(Basis(Vector3.BACK, s * 0.72), Vector3(s * 0.95, 1.05, 0))
        kit.xf = i._at * local
        kit.box(Vector3.ZERO, Vector3(0.09, 2.95, 3.4), cloth, 0.02)
        kit.box(Vector3(s * 0.05, -0.4, 0), Vector3(0.04, 0.3, 3.44), cloth.lightened(0.35))
        kit.xf = i._at
        i._solid(local, Vector3(0.14, 2.9, 3.4))
        kit.tube([Vector3(0, -0.1, s * 1.6), Vector3(0, 2.35, s * 1.6)], [0.06, 0.05], Color(0.45, 0.31, 0.2), 6)
    kit.box(Vector3(0, 0.03, 0), Vector3(2.3, 0.05, 3.2), Color(0.42, 0.32, 0.26))


static func campfire(i: Node3D, x: float, z: float) -> void:
    on_ground(i, x, z)
    var kit: Kit = i._kit()
    for k in 7:
        var a := k * TAU / 7.0
        kit.ball(Vector3(cos(a) * 0.75, 0.08, sin(a) * 0.75), Vector3(0.22, 0.17, 0.2), Color(0.45, 0.44, 0.47), 7, 5)
    for k in 4:
        var a := k * PI / 4.0
        kit.tube([Vector3(cos(a) * 0.55, 0.08, sin(a) * 0.55), Vector3(-cos(a) * 0.55, 0.22, -sin(a) * 0.55)], [0.09, 0.08], Color(0.32, 0.2, 0.14), 6)
    i.flame(Vector3(0, 0.1, 0), 1.0)


# ---------- Mer de Glace ----------

static func ice(i: Node3D) -> void:
    var c: Vector2 = i.ICE
    var side := Color(0.42, 0.7, 0.92)
    # Banquise en morceaux : on saute de plaque en plaque
    i.place(c.x, 0.1, c.y)
    rock(i, 6.4, 3.0, FROST, side, 11)
    shrine(i, Color(0.45, 0.9, 1.0), Color(0.66, 0.8, 0.94))
    for ring: Array in [[11.6, 7, 3.0, 0.4], [18.6, 10, 3.5, 0.0], [26.0, 13, 3.6, 0.2]]:
        for k in ring[1]:
            var a: float = ring[3] + k * TAU / ring[1]
            var r: float = ring[2] + sin(k * 2.7) * 0.5
            var p: Vector2 = c + Vector2.from_angle(a) * (ring[0] + sin(k * 4.1) * 0.8)
            i.place(p.x, [0.05, -0.15, 0.25][k % 3], p.y, k * 1.9)
            rock(i, r, 2.2, FROST.lerp(Color(0.62, 0.84, 1.0), 0.35 * float(k % 3)), side, 7 + k % 3)
            if k % 4 == 1:
                i._loot(Vector3(0.4, 0.02, 0.2))
            if k % 5 == 2:
                i.prop("pic_glace", i._at.origin.x + 1.6, i._at.origin.y - 0.1, i._at.origin.z + 0.9, k, 0.8)
    # Icebergs creusés, sommet praticable
    for q: Array in [[-24.0, -20.0, 5.2, 11.0], [27.0, -15.0, 4.6, 8.5], [-14.0, 27.0, 4.8, 9.5]]:
        var r: float = q[2]
        var h: float = q[3]
        i.place(c.x + q[0], -1.6, c.y + q[1], q[0])
        var kit: Kit = i._kit()
        kit.loft([[Vector3(0, -1.0, 0), r * 1.3, r * 1.2, side.darkened(0.2)], [Vector3(0, 1.8, 0), r * 1.32, r * 1.22, side.lerp(FROST, 0.4)], [Vector3(0.3, h * 0.42, 0), r * 1.12, r * 1.0, FROST], [Vector3(0, h * 0.55, 0.2), r * 1.2, r * 1.08, side.lerp(FROST, 0.5)],
            [Vector3(0.2, h * 0.85, 0), r * 1.04, r * 0.96, FROST], [Vector3(0, h, 0), r * 0.94, r * 0.88, Color(0.95, 0.98, 1.0)], [Vector3(0, h + 0.02, 0), r * 0.4, r * 0.4, Color.WHITE]], 9)
        i._pillar(Vector3(0, h * 0.25, 0), r * 1.12, h * 0.5)
        i._pillar(Vector3(0, h * 0.5, 0), r * 0.93, h)
        i._chest(Vector3(-1.0, h, 0.5), q[0])
        i._loot(Vector3(1.8, h, -0.8))
        i.prop("pic_glace", i._at.origin.x + 1.0, i._at.origin.y + h - 0.1, i._at.origin.z + 2.2, q[0], 1.1)
        var way := -Vector2(q[0], q[1]).normalized()
        var foot := c + Vector2(q[0], q[1]) + way * (r * 1.32 + 2.0)
        i.place(foot.x, 0.05, foot.y, 1.0)
        rock(i, 2.6, 2.2, FROST, side, 8)
        i._lift(Vector3(0, 0.02, 0), h + 1.0)
    # Navire pris dans la glace, couché sur le flanc
    var p: Vector2 = c + Vector2(21.0, 20.0)
    i._at = Transform3D(Basis(Vector3.UP, 0.75) * Basis(Vector3.RIGHT, 0.13) * Basis(Vector3.BACK, 0.05), Vector3(p.x, 0.3, p.y))
    var wood := Color(0.42, 0.29, 0.22)
    var hull := []
    for q: Array in [[-13.5, 0.3, 1.0, 2.4], [-11.0, 2.0, 2.3, 0.9], [-5.0, 3.1, 3.0, 0.2], [2.0, 3.3, 3.0, 0.1], [8.0, 3.0, 2.8, 0.4], [12.0, 2.4, 2.4, 0.9]]:
        hull.append([Vector3(q[0], q[3], 0), q[2], q[1], wood.darkened(0.12 if hull.size() % 2 else 0.0)])
    i._kit().loft(hull, 18, Vector3.UP, Vector3.BACK)
    i._solid(Transform3D(Basis.IDENTITY, Vector3(-1.0, 0.7, 0)), Vector3(20.0, 4.0, 4.6))
    i._solid(Transform3D(Basis.IDENTITY, Vector3(9.5, 1.4, 0)), Vector3(5.0, 3.6, 4.2))
    i.block(Vector3(-0.5, 2.95, 0), Vector3(20.0, 0.25, 5.4), wood.lightened(0.16), true, 0.03)
    for k in 9:
        i._kit().box(Vector3(-9.2 + k * 2.2, 3.09, 0), Vector3(0.08, 0.02, 5.3), wood.darkened(0.2))
    for s: float in [-1.0, 1.0]:
        for q: Array in [[-6.8, 7.0], [5.6, 7.6]]:
            i.block(Vector3(q[0], 3.45, s * 2.75), Vector3(q[1], 0.9, 0.18), wood, true, 0.03)
    i.block(Vector3(9.4, 4.2, 0), Vector3(4.4, 2.4, 4.4), wood.lightened(0.06), true, 0.06)
    i.block(Vector3(9.4, 5.5, 0), Vector3(5.0, 0.25, 5.0), wood.darkened(0.15), true, 0.04)
    for z: float in [-1.2, 0.0, 1.2]:
        i._kit().box(Vector3(7.18, 4.4, z), Vector3(0.06, 0.8, 0.7), Color(1.0, 0.82, 0.46), 0.0, Kit.GLOW)
    limb(i, [Vector3(-1.5, 2.8, 0), Vector3(-1.4, 9.0, 0), Vector3(-1.2, 13.5, 0)], [0.32, 0.24, 0.1], wood.darkened(0.1))
    limb(i, [Vector3(-1.3, 9.6, -4.2), Vector3(-1.3, 9.6, 4.2)], [0.13, 0.13], wood.darkened(0.1), Kit.MATTE, 7, false)
    for k in 5:
        i._kit().tube([Vector3(-1.3, 9.5, -3.4 + k * 1.6), Vector3(-0.6, 8.0 - (k % 2) * 0.6, -3.3 + k * 1.55), Vector3(-1.2, 6.2 - (k * 3 % 4) * 0.7, -3.1 + k * 1.5)], [0.5, 0.75, 0.18], Color(0.86, 0.88, 0.9), 6, Kit.MATTE, 0.1)
    limb(i, [Vector3(-12.5, 3.0, 0), Vector3(-17.5, 5.0, 0)], [0.24, 0.07], wood.darkened(0.1), Kit.MATTE, 8, false)
    i._chest(Vector3(4.6, 3.08, 0.0), -PI / 2.0)
    i._loot(Vector3(-5.0, 3.08, 1.0))
    i._loot(Vector3(9.6, 5.64, 0.6))
    # Passerelle tombée du bord
    var top := Vector3(-3.0, 3.0, -2.5)
    var low := Vector3(-3.0, -0.1, -8.6)
    i._kit().xf = i._at * Transform3D(Basis.looking_at((low - top).normalized(), Vector3.UP), (top + low) / 2.0)
    i._kit()
    var ramp := Transform3D(Basis.looking_at((low - top).normalized(), Vector3.UP), (top + low) / 2.0)
    var kit2: Kit = i._kit()
    kit2.xf = i._at * ramp
    kit2.box(Vector3.ZERO, Vector3(1.9, 0.16, top.distance_to(low) + 0.8), wood.lightened(0.2), 0.02)
    for k in 7:
        kit2.box(Vector3(0, 0.1, -2.9 + k), Vector3(1.8, 0.05, 0.1), wood)
    kit2.xf = i._at
    i._solid(ramp, Vector3(1.9, 0.18, top.distance_to(low) + 0.8))
    i._at = Transform3D(Basis.IDENTITY, i._at * low)
    i._at.origin.y = 0.0
    rock(i, 3.6, 2.2, FROST, side, 8)
    # Arches de glace sur la rive et campement
    for q: Array in [[1.9, 38.0, 5.5], [4.3, 38.5, 4.6]]:
        var s: Vector2 = c + Vector2.from_angle(q[0]) * q[1]
        on_ground(i, s.x, s.y, -q[0], -0.8)
        var path := []
        var radii := []
        for k in 11:
            var a := PI * k / 10.0
            path.append(Vector3(0, sin(a) * q[2] * 1.25, cos(a) * q[2]))
            radii.append(1.15 - sin(a) * 0.35)
        limb(i, path, radii, Color(0.62, 0.86, 1.0), Kit.MATTE, 8)
    for q: Array in [[2.3, 44.0, 3.6], [2.75, 47.0, 3.0], [0.75, 45.0, 3.4]]:
        var s: Vector2 = c + Vector2.from_angle(q[0]) * q[1]
        dome(i, s.x, s.y, -q[0] - PI / 2.0, q[2], Color(0.93, 0.97, 1.0), Color(0.64, 0.8, 0.93))
    var fire := c + Vector2.from_angle(2.52) * 40.5
    campfire(i, fire.x, fire.y)
    for k in 26:
        var a := k * TAU / 26.0 + 0.1
        var s: Vector2 = c + Vector2.from_angle(a) * (41.0 + sin(k * 3.1) * 2.0)
        if s.length() < 330.0 and i._road(s) > 5.0 and i._clear(Vector3(s.x, i.ground(s.x, s.y), s.y)) and k % 4 != 2:
            i.prop("pic_glace" if k % 3 else "sapin_neige", s.x, i.ground(s.x, s.y) - 0.2, s.y, k, 0.8 + 0.7 * absf(sin(k * 1.7)))
    for q: float in [1.2, 3.5]:
        var s: Vector2 = c + Vector2.from_angle(q) * 36.0
        i._pad(s.x, maxf(-0.3, i.ground(s.x, s.y)) + 0.3, s.y)


# ---------- Forges du Titan ----------

static func forge(i: Node3D) -> void:
    var c: Vector2 = i.FORGE
    var stone := Color(0.33, 0.29, 0.33)
    # Enclume et marteau de géant
    i.place(c.x, 0.0, c.y, 0.45)
    i.block(Vector3(0, 0.4, 0), Vector3(9.0, 1.2, 6.4), stone.darkened(0.1), true, 0.16)
    var kit: Kit = i._kit()
    kit.loft([[Vector3(0, 0.9, 0), 3.4, 2.3, IRON, null, 4.0], [Vector3(0, 1.8, 0), 2.1, 1.45, IRON.darkened(0.1), null, 4.0], [Vector3(0, 3.0, 0), 1.9, 1.3, IRON.darkened(0.1), null, 4.0], [Vector3(0, 4.0, 0), 3.6, 1.9, IRON, null, 4.0], [Vector3(0, 5.6, 0), 4.2, 2.0, IRON.lightened(0.12), null, 5.0], [Vector3(0, 5.62, 0), 3.9, 1.8, IRON.lightened(0.2), null, 5.0]], 20, Vector3.RIGHT, Vector3.BACK, Kit.METAL)
    kit.loft([[Vector3(3.6, 4.9, 0), 0.75, 1.6, IRON.lightened(0.12)], [Vector3(5.6, 5.1, 0), 0.5, 0.95, IRON.lightened(0.12)], [Vector3(7.4, 5.42, 0), 0.08, 0.1, IRON.lightened(0.2)]], 14, Vector3.UP, Vector3.BACK, Kit.METAL)
    i._solid(Transform3D(Basis.IDENTITY, Vector3(0, 2.4, 0)), Vector3(4.2, 3.4, 2.9))
    i._solid(Transform3D(Basis.IDENTITY, Vector3(0, 4.85, 0)), Vector3(8.2, 1.5, 3.9))
    i._solid(Transform3D(Basis.IDENTITY, Vector3(5.4, 5.1, 0)), Vector3(3.4, 0.7, 1.7))
    kit.box(Vector3(-0.6, 5.72, 0), Vector3(4.6, 0.2, 0.9), Color(1.0, 0.55, 0.16), 0.05, Kit.GLOW)
    i._chest(Vector3(2.6, 5.62, 0.6), 0.3)
    # Marteau planté, manche vers le ciel
    var grip := Vector3(-11.5, 12.5, -3.5)
    var head := Vector3(-6.2, 2.2, -1.6)
    limb(i, [head, head.lerp(grip, 0.5), grip], [0.5, 0.42, 0.5], Color(0.4, 0.26, 0.2), Kit.MATTE, 12)
    var hold := Transform3D(Basis.looking_at((grip - head).normalized(), Vector3.UP), head)
    kit.xf = i._at * hold
    kit.box(Vector3.ZERO, Vector3(6.4, 3.0, 3.0), IRON.darkened(0.05), 0.3, Kit.METAL)
    for s: float in [-1.0, 1.0]:
        kit.box(Vector3(s * 2.5, 0, 0), Vector3(0.5, 3.24, 3.24), GOLD.darkened(0.2), 0.1, Kit.METAL)
        kit.box(Vector3(s * 1.0, 0, 1.53), Vector3(0.22, 1.7, 0.06), LAVA, 0.0, Kit.GLOW)
        kit.box(Vector3(s * 1.0, 1.53, 0), Vector3(0.22, 0.06, 1.7), LAVA, 0.0, Kit.GLOW)
    for k in 6:
        kit.box(Vector3(0, 0, -3.6 - k * 1.3), Vector3(1.05, 1.05, 0.3), GOLD.darkened(0.25), 0.08, Kit.METAL)
    kit.xf = i._at
    i._solid(hold, Vector3(6.4, 3.0, 3.0))
    i._lift(Vector3(0.5, 0.05, 5.2), 7.2)
    # Quatre ponts par-dessus la douve
    for k in 4:
        var a := k * PI / 2.0
        i._at = Transform3D(Basis(Vector3.UP, -a), Vector3(c.x + cos(a) * 17.0, 0.0, c.y + sin(a) * 17.0))
        i.block(Vector3(0, 0.12, 0), Vector3(8.6, 0.5, 3.6), stone, true, 0.08)
        for s: float in [-1.0, 1.0]:
            for x: float in [-4.0, 4.0]:
                i.block(Vector3(x, 1.0, s * 1.75), Vector3(0.7, 2.0, 0.7), stone.lightened(0.08), true, 0.1)
                i.flame(Vector3(x, 1.95, s * 1.75), 0.75)
            i._kit().tube([Vector3(-4.0, 1.5, s * 1.75), Vector3(-2.0, 0.95, s * 1.75), Vector3(0, 0.78, s * 1.75), Vector3(2.0, 0.95, s * 1.75), Vector3(4.0, 1.5, s * 1.75)], [0.07, 0.07, 0.07, 0.07, 0.07], IRON.darkened(0.3), 6, Kit.METAL)
    # Cheminées et leurs flammes
    for k in 4:
        var a := k * PI / 2.0 + 0.36
        var p: Vector2 = c + Vector2.from_angle(a) * 29.0
        var h: float = [13.0, 17.0, 11.0, 15.0][k]
        i.place(p.x, 0.0, p.y, -a)
        kit = i._kit()
        kit.lathe(Vector3(0, -0.5, 0), Vector3.UP, [[0, 3.3], [1.6, 3.0], [1.9, 2.5], [h * 0.55, 1.9], [h * 0.55, 2.3], [h * 0.6, 2.3], [h * 0.6, 1.8], [h - 0.6, 1.6], [h, 2.5], [h + 0.5, 2.5], [h + 0.5, 1.5], [h - 0.4, 1.4]], stone.darkened(0.12), 16)
        for q in 4:
            var b := q * PI / 2.0
            kit.box(Vector3(cos(b) * 2.15, h * 0.3, sin(b) * 2.15), Vector3(0.36, h * 0.3, 0.36), LAVA, 0.05, Kit.GLOW)
        i._pillar(Vector3(0, h * 0.5, 0), 2.3, h + 0.9)
        i.flame(Vector3(0, h - 0.4, 0), 3.2)
        if k % 2 == 0:
            i._lift(Vector3(-4.6, 0.05, 0), h + 3.2)
    # Halles de fonte
    for q: Array in [[9.0, 28.0, 0.35], [-13.0, -25.0, 1.57], [-24.0, 14.0, PI]]:
        _hall(i, c.x + q[0], c.y + q[1], q[2])
    # Main du titan sortie de terre : on s'abrite dans la paume
    i.place(c.x + 6.0, 0.0, c.y - 30.0, 0.3)
    kit = i._kit()
    kit.loft([[Vector3(0, -1.5, 0), 2.2, 1.9, stone.darkened(0.2)], [Vector3(0, 1.0, 0), 2.1, 1.8, stone], [Vector3(0, 2.6, 0.2), 3.0, 2.1, stone.lightened(0.05)], [Vector3(0, 4.2, 0.4), 3.7, 2.2, stone.lightened(0.05)], [Vector3(0, 4.7, 0.3), 3.3, 1.9, stone.lightened(0.12)]], 14)
    i._pillar(Vector3(0, 2.1, 0.2), 2.5, 5.2)
    for k in 4:
        var x := -2.7 + k * 1.8
        var tall := 3.9 - absf(k - 1.3) * 0.5
        limb(i, [Vector3(x, 3.6, -1.3), Vector3(x * 1.12, 4.7 + tall * 0.45, -2.3), Vector3(x * 1.12, 4.7 + tall * 0.85, -1.7), Vector3(x * 1.05, 4.6 + tall, -0.4)], [0.85, 0.74, 0.62, 0.36], stone.lightened(0.03 * (k % 2)), Kit.MATTE, 9)
        for t: float in [0.45, 0.85]:
            kit.ball(Vector3(x * 1.12, 4.7 + tall * t, -2.3 + (t - 0.45) * 1.5), Vector3(0.8, 0.34, 0.8), stone.darkened(0.12), 10, 6)
    limb(i, [Vector3(3.0, 2.8, 0.8), Vector3(4.6, 4.2, 1.4), Vector3(4.7, 6.0, 1.6)], [0.95, 0.78, 0.4], stone, Kit.MATTE, 9)
    kit.lathe(Vector3(0, 4.72, 0.4), Vector3.UP, [[0, 0.9], [0.02, 0.86], [0.02, 0.6], [0.0, 0.56]], LAVA, 20, Kit.GLOW)
    i._chest(Vector3(0, 4.7, 0.4), 0.0)
    i._lift(Vector3(0, 0.05, 5.0), 6.4)
    # Sanctuaire au bord des coulées
    i.place(c.x - 28.5, 0.0, c.y - 3.5, 0.2)
    shrine(i, LAVA, Color(0.36, 0.31, 0.36))
    for k in 30:
        var a := k * 2.4
        var p: Vector2 = c + Vector2.from_angle(a) * (23.0 + fmod(k * 1.37, 15.0))
        if i._channel(p) > 2.0 and i._road(p) > 4.0 and i._clear(Vector3(p.x, i.ground(p.x, p.y), p.y)) and _open(i, p, 4.0):
            i.prop("basalte" if k % 3 else "roche_noire", p.x, i.ground(p.x, p.y) - 0.2, p.y, a, 0.8 + 0.5 * absf(sin(k * 1.9)))
    i._pad(c.x + 10.5, 0.15, c.y + 7.5)
    for k in 5:
        var p: Vector2 = c + Vector2.from_angle(k * TAU / 5.0 + 0.2) * 12.3
        i.place(p.x, 0.0, p.y)
        i._loot(Vector3.ZERO)


# Assez loin des bâtiments, sanctuaires et bouches de vent déjà posés.
static func _open(i: Node3D, p: Vector2, gap: float) -> bool:
    for home: Vector3 in i._homes:
        if p.distance_to(Vector2(home.x, home.y)) < home.z + gap * 0.5:
            return false
    for list: Array in [i.relic_spots, i.jump_pads, i.lifts.map(func(q: Dictionary) -> Vector3: return q["pos"]), i.chests.map(func(q: Transform3D) -> Vector3: return q.origin)]:
        for spot: Vector3 in list:
            if p.distance_to(Vector2(spot.x, spot.z)) < gap:
                return false
    return true


static func _hall(i: Node3D, x: float, z: float, angle: float) -> void:
    var stone := Color(0.36, 0.31, 0.34)
    seat(i, x, z, angle, 12.0, 9.0)
    i._homes.append(Vector3(x, z, 7.5))
    i.block(Vector3(0, -0.4, 0), Vector3(12.0, 1.0, 9.0), stone.darkened(0.15), true, 0.08)
    i.block(Vector3(0, -1.8, 0), Vector3(11.6, 2.0, 8.6), stone.darkened(0.25))
    steps(i, Vector3(0, 0.05, 4.5), 1.0, 5.0, stone.darkened(0.1))
    for s: float in [-1.0, 1.0]:
        for k in 3:
            i.block(Vector3(s * 5.2, 2.5, -3.6 + k * 3.6), Vector3(1.0, 4.9, 1.0), stone, true, 0.12)
            i.block(Vector3(s * 5.2, 0.35, -3.6 + k * 3.6), Vector3(1.4, 0.6, 1.4), stone.lightened(0.08), true, 0.1)
    i.block(Vector3(0, 5.2, 0), Vector3(13.0, 0.7, 10.0), stone.darkened(0.08), true, 0.14)
    i.block(Vector3(0, 5.8, 0), Vector3(9.0, 0.6, 7.0), stone, true, 0.14)
    # Fourneau : gueule de feu au fond
    i.block(Vector3(0, 2.0, -3.9), Vector3(7.0, 4.0, 1.6), stone.darkened(0.2), true, 0.12)
    var kit: Kit = i._kit()
    kit.lathe(Vector3(0, 1.7, -3.15), Vector3.BACK, [[0.0, 1.35], [0.12, 1.3], [0.12, 1.05], [0.0, 1.0]], IRON, 20, Kit.METAL)
    kit.lathe(Vector3(0, 1.7, -3.1), Vector3.BACK, [[0.0, 1.05], [0.02, 0.0]], Color(1.0, 0.56, 0.14), 20, Kit.GLOW)
    for s: float in [-1.0, 1.0]:
        kit.box(Vector3(s * 2.6, 2.2, -3.08), Vector3(0.5, 2.4, 0.08), LAVA, 0.0, Kit.GLOW)
        # Engrenages contre les piliers
        kit.lathe(Vector3(s * 5.75, 3.0, 0), Vector3(s, 0, 0), [[0, 1.3], [0.25, 1.3], [0.25, 0.9], [0.1, 0.85], [0.1, 0.35], [0.35, 0.3], [0.35, 0.0]], GOLD.darkened(0.35), 24, Kit.METAL)
        for k in 10:
            var a := k * TAU / 10.0
            kit.xf = i._at * Transform3D(Basis(Vector3.RIGHT, a), Vector3(s * 5.88, 3.0, 0))
            kit.box(Vector3(0, 1.4, 0), Vector3(0.24, 0.36, 0.34), GOLD.darkened(0.35), 0.04, Kit.METAL)
        kit.xf = i._at
    i.block(Vector3(3.2, 0.6, 1.2), Vector3(1.6, 1.0, 1.2), Color(0.42, 0.3, 0.24), true, 0.05)
    i._chest(Vector3(-3.0, 0.1, -1.8), 0.4)
    i._loot(Vector3(0.6, 0.1, 1.4))


# ---------- Ossuaire des Géantes ----------

static func bones(i: Node3D) -> void:
    var c: Vector2 = i.BONES
    _skeleton(i, c, 0.35, 1.0)
    _skeleton(i, c + Vector2(-26.0, 27.0), 2.3, 0.52)
    _skeleton(i, c + Vector2(33.0, -24.0), -0.9, 0.46)
    # Défenses plantées et feux d'esprits
    for k in 13:
        var a := k * TAU / 13.0 + 0.25
        var p: Vector2 = c + Vector2.from_angle(a) * (25.0 + sin(k * 2.2) * 6.0)
        if i._road(p) < 5.0 or not _open(i, p, 4.0):
            continue
        on_ground(i, p.x, p.y, -a, -0.6)
        var h := 3.5 + absf(sin(k * 1.9)) * 3.5
        limb(i, [Vector3.ZERO, Vector3(-0.5, h * 0.5, 0), Vector3(-0.1, h * 0.85, 0), Vector3(0.9, h, 0)], [0.55, 0.44, 0.27, 0.04], BONE.darkened(0.05 * (k % 3)), Kit.MATTE, 8)
        if k % 2 == 0:
            i.flame(Vector3(1.6, 1.4, 0.8), -0.9)
            loot_low(i, Vector3(2.2, 0, -1.0))
    # Autel des chasseurs de tempêtes
    on_ground(i, c.x + 6.0, c.y - 24.0, 0.4, 0.1)
    shrine(i, Color(0.5, 1.0, 0.9), Color(0.74, 0.74, 0.7))
    for q: Array in [[-24.0, -16.0, 0.7, Color(0.36, 0.5, 0.55)], [-27.0, -10.5, 1.5, Color(0.62, 0.42, 0.36)], [25.0, 22.0, -2.3, Color(0.36, 0.5, 0.55)]]:
        tent(i, c.x + q[0], c.y + q[1], q[2], q[3])
        i._loot(Vector3(0, 0.08, 0))
    campfire(i, c.x - 22.0, c.y - 10.5)
    on_ground(i, c.x - 20.0, c.y - 16.0, 2.4)
    i._chest(Vector3.ZERO)
    var s: Vector2 = c + Vector2(17.0, 14.0)
    i._pad(s.x, i.ground(s.x, s.y) + 0.15, s.y)


# Squelette de baleine géante. Échelle 1 : 62 m du museau à la queue.
static func _skeleton(i: Node3D, c: Vector2, angle: float, size: float) -> void:
    var base: float = i.ground(c.x, c.y)
    var at := Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * size), Vector3(c.x, base, c.y))
    # Hauteur de l'échine le long du corps (x)
    var spine := func(x: float) -> Vector3: return Vector3(x, 10.5 * (1.0 - smoothstep(8.0, 34.0, x)) * (0.86 + 0.14 * smoothstep(-22.0, -4.0, x)) + 0.4, sin(x * 0.11) * 1.4)
    i._at = at
    var kit: Kit = i._kit()
    var x := -17.0
    var last: Vector3 = spine.call(x)
    while x < 35.0:
        var pos: Vector3 = spine.call(x)
        var next: Vector3 = spine.call(x + 1.0)
        var way := (next - pos).normalized()
        var r := lerpf(1.0, 0.3, smoothstep(2.0, 35.0, x))
        kit.xf = at
        kit.lathe(pos - way * 0.55, way, [[0, r * 0.55], [0.02, r], [0.3, r * 0.82], [0.8, r * 0.82], [1.1, r], [1.12, 0.0]], BONE, 12)
        kit.tube([pos, pos + Vector3(0.25, r * 2.3, 0)], [r * 0.34, r * 0.12], BONE.darkened(0.04), 6, Kit.MATTE, 0.5)
        for s: float in [-1.0, 1.0]:
            kit.tube([pos, pos + Vector3(0.2, r * 0.2, s * r * 2.0)], [r * 0.28, r * 0.08], BONE.darkened(0.06), 6)
        x += 1.75
    i._at = Transform3D(Basis(Vector3.UP, angle), at.origin)
    for k in 13:
        var a: Vector3 = spine.call(-17.0 + k * 4.0) * size
        var b: Vector3 = spine.call(-13.0 + k * 4.0) * size
        i._solid(Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP), (a + b) / 2.0 + Vector3(0, 0.3 * size, 0)), Vector3(1.8 * size, 1.3 * size, a.distance_to(b) + 0.2))
    # Côtes : une nef que l'on traverse à pied
    for k in 10:
        var root: Vector3 = spine.call(-13.0 + k * 2.9)
        var wide := (7.6 - absf(k - 3.5) * 0.55)
        for s: float in [-1.0, 1.0]:
            if size > 0.9 and (k == 7 and s > 0.0 or k == 2 and s < 0.0):
                continue
            var path := []
            for q: Vector2 in [Vector2(0.05, 1.0), Vector2(0.55, 1.0), Vector2(0.95, 0.72), Vector2(1.0, 0.38), Vector2(0.78, -0.07)]:
                path.append((Vector3(root.x + q.x * 0.9, root.y * q.y, root.z + s * q.x * wide)) * size)
            limb(i, path, [0.55 * size, 0.5 * size, 0.42 * size, 0.36 * size, 0.24 * size], BONE.darkened(0.03 * (k % 3)), Kit.MATTE, 8)
    # Crâne posé sur ses mâchoires
    var skull: Array = []
    for q: Array in [[-41.0, 2.1, 0.25, 0.2], [-37.0, 3.0, 1.5, 0.7], [-31.0, 4.4, 2.5, 1.2], [-26.0, 5.9, 4.0, 2.0], [-21.5, 7.0, 4.5, 2.6], [-18.5, 7.6, 3.0, 2.2], [-17.0, 7.8, 1.2, 1.2]]:
        skull.append([Vector3(q[0], q[1], 0) * size, q[3] * size, q[2] * size, BONE.lightened(0.03)])
    kit = i._kit()
    kit.loft(skull, 18, Vector3.UP, Vector3.BACK)
    for s: float in [-1.0, 1.0]:
        kit.ball(Vector3(-22.5, 6.6, s * 4.1) * size, Vector3(1.35, 1.0, 0.7) * size, Color(0.13, 0.15, 0.19), 14, 10)
        kit.ball(Vector3(-22.6, 6.6, s * 4.55) * size, Vector3(0.42, 0.42, 0.36) * size, Color(0.55, 1.0, 0.95), 10, 8, Kit.GLOW)
        limb(i, [Vector3(-18.5, 5.6, s * 4.2) * size, Vector3(-21.0, 1.2, s * 5.4) * size, Vector3(-30.0, 0.5, s * 4.4) * size, Vector3(-40.0, 0.7, s * 0.7) * size], [0.8 * size, 0.85 * size, 0.62 * size, 0.3 * size], BONE.darkened(0.05), Kit.MATTE, 9)
        for k in 9:
            kit.tube([Vector3(-24.5 - k * 1.6, 3.6 - k * 0.14, s * (3.1 - k * 0.27)) * size, Vector3(-24.6 - k * 1.6, 1.9 - k * 0.1, s * (3.0 - k * 0.27)) * size], [0.2 * size, 0.02], BONE.lightened(0.05), 5)
    i._solid(Transform3D(Basis(Vector3.BACK, 0.2), Vector3(-29.5, 4.7, 0) * size), Vector3(18.0, 1.8, 5.0) * size)
    i._solid(Transform3D(Basis.IDENTITY, Vector3(-21.5, 7.0, 0) * size), Vector3(6.5, 4.6, 7.8) * size)
    if size > 0.9:
        chest_low(i, Vector3(-24.0, 0, 0), -PI / 2.0)
        loot_low(i, Vector3(-29.0, 0, 0.6))
        loot_low(i, Vector3(3.0, 0, 1.0))
        chest_low(i, Vector3(8.5, 0, -1.5), PI / 2.0)
        # Le souffle qui monte entre les côtes
        updraft(i, i._at * Vector3(-2.45, 0, 3.6), base + 13.5)
        updraft(i, i._at * Vector3(-20.6, 0, -8.4), base + 12.5)
        i._chest(Vector3(-22.0, 9.32, 0.0), PI / 2.0)
    else:
        loot_low(i, Vector3.ZERO)
        chest_low(i, Vector3(4.0 * size, 0, 0), PI / 2.0)


# ---------- Jardins Suspendus ----------

static func gardens(i: Node3D) -> void:
    var c: Vector2 = i.GARDENS
    var grass := Color(0.62, 0.42, 0.84)
    var earth := Color(0.36, 0.28, 0.5)
    # Rochers flottants : un escalier de lune qui monte en spirale
    var steps := 17
    for k in steps:
        var t := k / float(steps - 1)
        var a := k * 0.62
        var r := lerpf(20.0, 8.0, t)
        var y := 2.2 + k * 1.75
        var wide := 2.3 + absf(sin(k * 2.3)) * 1.2
        i.place(c.x + cos(a) * r, y, c.y + sin(a) * r, k * 1.1)
        rock(i, wide, 2.6 + wide * 0.5, grass.lerp(Color(0.95, 0.6, 0.85), 0.4 * float(k % 3)), earth, 8 + k % 3)
        i._kit().ball(Vector3(wide * 0.1, -2.4 - wide * 0.4, 0), Vector3(0.22, 0.6, 0.22), Color(0.8, 0.5, 1.0), 6, 4, Kit.GLOW)
        if k % 4 == 2:
            i._loot(Vector3(0.3, 0.02, 0.2))
        elif k % 4 == 0 and k > 0:
            i.prop("arbre_cristal", i._at.origin.x + wide * 0.45, y - 0.1, i._at.origin.z, k, 0.55)
    # Terrasse du sommet
    i.place(c.x, 31.5, c.y)
    rock(i, 6.6, 6.0, grass, earth, 14)
    shrine(i, Color(0.9, 0.6, 1.0), Color(0.72, 0.62, 0.84))
    i._chest(Vector3(4.2, 0.02, 1.2), -PI / 2.0)
    # Cœur brisé : deux moitiés de lune autour d'une lumière
    var kit: Kit = i._kit()
    for s: float in [-1.0, 1.0]:
        kit.xf = i._at * Transform3D(Basis(Vector3.BACK, s * 0.24), Vector3(s * 1.1, 10.5, 0))
        kit.lathe(Vector3.ZERO, Vector3(s, 0, 0), [[0.0, 0.0], [0.0, 3.2, Color(0.72, 0.5, 0.95)], [0.0, 4.3, Color(0.5, 0.4, 0.66)], [1.6, 3.95], [3.0, 2.9], [3.9, 1.4], [4.15, 0.0]], Color(0.56, 0.46, 0.72), 20)
    kit.xf = i._at
    kit.ball(Vector3(0, 10.5, 0), Vector3.ONE * 1.5, Color(1.0, 0.86, 1.0), 18, 12, Kit.GLOW)
    # Anneaux qui tournent lentement
    for k in 2:
        var ring := Kit.new()
        var path := []
        var radii := []
        var r := 7.2 + k * 1.6
        for s in 41:
            path.append(Vector3(cos(s * TAU / 40.0) * r, 0, sin(s * TAU / 40.0) * r))
            radii.append(0.16 - k * 0.04)
        ring.tube(path, radii, [GOLD, PINK][k], 7, [Kit.METAL, Kit.GLOW][k])
        for s in 6:
            ring.ball(Vector3(cos(s * TAU / 6.0) * r, 0, sin(s * TAU / 6.0) * r), Vector3.ONE * 0.4, Color(0.85, 0.7, 1.0), 8, 6, Kit.GLOW)
        i.spinner(ring, Vector3(c.x, 42.0, c.y), Vector3(0.45 - k * 0.9, 0, 0.2), Vector3(0, 0.25 - k * 0.45, 0))
    # Au sol : temple renversé, arbres de cristal, cratères
    for k in 6:
        var a := k * TAU / 6.0
        var p: Vector2 = c + Vector2.from_angle(a) * 13.0
        on_ground(i, p.x, p.y, -a)
        if k % 2 == 0:
            i._column(Vector3(0, -0.2, 0), 7.0, Color(0.8, 0.7, 0.9))
        else:
            i._column(Vector3(0, 3.0 + k * 0.5, 0), 5.0, Color(0.8, 0.7, 0.9))
            i._loot(Vector3(0, 0.05, 0))
    on_ground(i, c.x, c.y)
    i._kit().lathe(Vector3(0, 0.02, 0), Vector3.UP, [[0, 6.0], [0.12, 5.8], [0.12, 5.5], [0.06, 5.4], [0.06, 0.0]], Color(0.7, 0.58, 0.82), 32)
    i._kit().lathe(Vector3(0, 0.14, 0), Vector3.UP, [[0, 4.6], [0.01, 4.5], [0.01, 4.2], [0.0, 4.1]], Color(0.95, 0.7, 1.0), 32, Kit.GLOW)
    i._chest(Vector3(0, 0.12, 0), 0.8)
    for q: Array in [[24.0, 8.0, -1.9, 3.6], [-22.0, -14.0, 1.0, 3.8], [-6.0, 27.0, PI, 3.4]]:
        dome(i, c.x + q[0], c.y + q[1], q[2], q[3], Color(0.78, 0.66, 0.9), Color(0.5, 0.38, 0.66))
    for p: Vector2 in i._scatter(c, 32.0, 26, 5.0, 9.0):
        if _open(i, p, 4.5):
            i.prop(["arbre_cristal", "cristal", "arbre_cristal"][int(absf(p.x)) % 3], p.x, i.ground(p.x, p.y) - 0.15, p.y, p.x, i._rng.randf_range(0.8, 1.4))
    i._pad(c.x + 11.0, i.ground(c.x + 11.0, c.y - 11.0) + 0.15, c.y - 11.0)


# ---------- Canyon des Vents ----------

static func canyon(i: Node3D) -> void:
    var c: Vector2 = i.CANYON
    var axis: Vector2 = i._wind_axis
    var side := axis.orthogonal()
    var turn := -axis.angle()
    var wood := Color(0.55, 0.36, 0.24)
    # Point du couloir décalé de « across » par rapport à son milieu
    var spot := func(along: float, across: float) -> Vector2: return c + axis * along + side * (across - sin(along * 0.11) * 4.5)
    # Ponts de corde entre les deux falaises
    for along: float in [-16.0, 1.0, 17.0]:
        var a: Vector2 = spot.call(along, -16.6)
        var b: Vector2 = spot.call(along, 16.6)
        var ya: float = i.ground(a.x, a.y)
        var yb: float = i.ground(b.x, b.y)
        var from := Vector3(a.x, ya + 0.1, a.y)
        var to := Vector3(b.x, yb + 0.1, b.y)
        var n := 22
        var before := from
        for k in range(1, n + 1):
            var t := k / float(n)
            var here := from.lerp(to, t) - Vector3(0, sin(t * PI) * 1.7, 0)
            i._at = Transform3D(Basis.looking_at((here - before).normalized(), Vector3.UP), (here + before) / 2.0)
            i.block(Vector3.ZERO, Vector3(2.4, 0.14, before.distance_to(here) - 0.12), wood.lightened(0.05 * (k % 3)), false, 0.02)
            i._solid(Transform3D.IDENTITY, Vector3(2.4, 0.2, before.distance_to(here) + 0.1))
            for s: float in [-1.2, 1.2]:
                i._kit().tube([Vector3(s, 1.0, before.distance_to(here) / 2.0), Vector3(s, 1.0, -before.distance_to(here) / 2.0)], [0.05, 0.05], Color(0.8, 0.68, 0.46), 5)
                if k % 3 == 0:
                    i._kit().tube([Vector3(s, 0, 0), Vector3(s, 1.0, 0)], [0.05, 0.05], wood.darkened(0.2), 5)
            before = here
        for end: Vector3 in [from, to]:
            i.place(end.x, end.y - 0.4, end.z, turn)
            for s: float in [-1.35, 1.35]:
                i.block(Vector3(s, 1.0, 0), Vector3(0.4, 2.6, 0.4), wood.darkened(0.2), true, 0.05)
        i._at = Transform3D(Basis.IDENTITY, from.lerp(to, 0.5) - Vector3(0, 1.6, 0))
        i._loot(Vector3.ZERO)
    # Éoliennes sur les plateaux
    for q: Array in [[-10.0, 21.0], [9.0, 22.0], [-6.0, -21.0], [13.0, -21.5]]:
        var p: Vector2 = spot.call(q[0], q[1])
        var y: float = i.ground(p.x, p.y)
        i.place(p.x, y - 0.5, p.y, turn)
        i._kit().lathe(Vector3.ZERO, Vector3.UP, [[0, 0.75], [0.8, 0.6], [12.5, 0.28], [12.5, 0.0]], Color(0.9, 0.86, 0.8), 14)
        i._kit().ball(Vector3(0.2, 12.7, 0), Vector3(0.9, 0.45, 0.45), Color(0.85, 0.42, 0.28), 12, 8)
        i._pillar(Vector3(0, 6.0, 0), 0.5, 12.0)
        var blades := Kit.new()
        blades.ball(Vector3.ZERO, Vector3(0.4, 0.4, 0.4), Color(0.85, 0.42, 0.28), 10, 8)
        for k in 3:
            blades.xf = Transform3D(Basis(Vector3.RIGHT, k * TAU / 3.0), Vector3.ZERO)
            blades.tube([Vector3(0, 0.2, 0), Vector3(0, 1.4, 0.18), Vector3(0, 5.6, 0.05)], [0.16, 0.42, 0.08], Color(0.96, 0.93, 0.88), 6, Kit.MATTE, 0.2)
        i.spinner(blades, i._at * Vector3(-0.95, 12.7, 0), Vector3(0, turn, 0), Vector3(1.7, 0, 0))
    # Maisons troglodytes sur la première terrasse
    for q: Array in [[-9.0, 11.6, 0.0], [7.0, -11.8, PI], [14.0, 11.5, 0.0]]:
        var p: Vector2 = spot.call(q[0], q[1])
        seat(i, p.x, p.y, turn + q[2], 6.0, 4.0)
        i._homes.append(Vector3(p.x, p.y, 4.0))
        var clay := Color(0.88, 0.62, 0.42)
        i._wall(Vector3(-3.0, 0, -1.9), 6.0, 2.9, false, [[2.2, 1.6, 0.0, 2.3]], clay, wood)
        for s: float in [-3.0, 3.0]:
            i.block(Vector3(s, 1.45, 0.1), Vector3(0.3, 2.9, 4.0), clay, true)
        i.block(Vector3(0, 3.0, 0.1), Vector3(6.8, 0.3, 4.6), clay.darkened(0.15), true, 0.06)
        for k in 5:
            i._kit().tube([Vector3(-2.4 + k * 1.2, 2.75, -2.5), Vector3(-2.4 + k * 1.2, 2.75, -1.6)], [0.11, 0.11], wood.darkened(0.2), 6)
        i.block(Vector3(0, -0.85, 0), Vector3(6.6, 2.0, 4.6), clay.darkened(0.3))
        steps(i, Vector3(0, 0.1, -2.3), -1.0, 2.4, clay.darkened(0.25))
        i.block(Vector3(0, 1.4, 3.7), Vector3(6.7, 3.3, 3.4), Color(0.78, 0.44, 0.28), true, 0.3)
        i._kit().box(Vector3(0, 0.17, 0), Vector3(5.7, 0.05, 3.6), Color(0.72, 0.3, 0.28))
        i._chest(Vector3(1.9, 0.2, 0.6), PI)
        i._loot(Vector3(-1.6, 0.2, 0.3))
    # Colonnes de vent au fond du couloir, sanctuaire à la sortie
    for q: Array in [[-16.0, 3.4], [17.0, -3.4]]:
        var a: Vector2 = spot.call(q[0], -16.6)
        var b: Vector2 = spot.call(q[0], 16.6)
        var p: Vector2 = a.lerp(b, 0.5) + axis * q[1]
        updraft(i, Vector3(p.x, 0, p.y), (i.ground(a.x, a.y) + i.ground(b.x, b.y)) / 2.0 + 1.2)
    var out: Vector2 = spot.call(-31.0, 0.0)
    on_ground(i, out.x, out.y, turn)
    shrine(i, Color(1.0, 0.8, 0.4), Color(0.78, 0.5, 0.36))
    for along: float in [-22.0, 2.0, 25.0]:
        var p: Vector2 = spot.call(along, 4.4 * signf(sin(along)))
        on_ground(i, p.x, p.y)
        i._chest(Vector3.ZERO, along)
        var calm := Vector2.ZERO
        var gap := 99.0
        for way: Vector2 in [axis, -axis, side, -side]:
            var q := p + way * 1.8
            if absf(i.ground(q.x, q.y) - i.ground(p.x, p.y)) < gap:
                gap = absf(i.ground(q.x, q.y) - i.ground(p.x, p.y))
                calm = way * 1.8
        loot_low(i, Vector3(calm.x, 0, calm.y))
    # Cheminées de fées
    for k in 11:
        var a := k * TAU / 11.0 + 0.3
        var p: Vector2 = c + Vector2.from_angle(a) * (37.0 + sin(k * 2.0) * 4.0)
        if p.length() > 326.0 or i._road(p) < 5.0 or i._gorge(p).x < 9.0 or not _open(i, p, 5.0):
            continue
        on_ground(i, p.x, p.y, a, -0.4)
        var h := 4.0 + absf(sin(k * 1.3)) * 4.5
        i._kit().loft([[Vector3.ZERO, 1.5, 1.4, Color(0.72, 0.34, 0.22)], [Vector3(0.1, h * 0.35, 0), 1.0, 0.95, Color(0.9, 0.54, 0.32)], [Vector3(0, h * 0.7, 0.1), 0.72, 0.7, Color(0.62, 0.28, 0.22)], [Vector3(0, h * 0.8, 0), 1.35, 1.25, Color(0.5, 0.26, 0.22)], [Vector3(0.1, h, 0), 1.1, 1.0, Color(0.56, 0.3, 0.24)], [Vector3(0.1, h + 0.1, 0), 0.4, 0.4, Color(0.6, 0.34, 0.26)]], 9)
        i._pillar(Vector3(0, h * 0.4, 0), 1.0, h * 0.8)
        i._pillar(Vector3(0, h * 0.9, 0), 1.2, h * 0.24)


# ---------- Plaine d'Orage ----------

static func storm(i: Node3D) -> void:
    var c: Vector2 = i.STORM
    var steel := Color(0.36, 0.4, 0.5)
    var volt := Color(0.62, 0.82, 1.0)
    # Grande bobine
    on_ground(i, c.x, c.y)
    var kit: Kit = i._kit()
    kit.lathe(Vector3(0, -0.6, 0), Vector3.UP, [[0, 7.2], [1.0, 7.0], [1.0, 5.4], [1.9, 5.0], [1.9, 0.0]], Color(0.34, 0.36, 0.44), 28)
    i._pillar(Vector3(0, -0.1, 0), 7.0, 1.0)
    i._pillar(Vector3(0, 0.65, 0), 5.0, 1.3)
    kit.lathe(Vector3(0, 1.2, 0), Vector3.UP, [[0, 2.4], [1.0, 1.9], [20.0, 1.2], [20.0, 0.0]], steel, 20, Kit.METAL)
    i._pillar(Vector3(0, 11.0, 0), 1.8, 20.0)
    var path := []
    var radii := []
    for s in 121:
        var t := s / 120.0
        path.append(Vector3(cos(t * TAU * 11.0) * lerpf(2.5, 1.6, t), 2.4 + t * 15.0, sin(t * TAU * 11.0) * lerpf(2.5, 1.6, t)))
        radii.append(0.13)
    kit.tube(path, radii, Color(0.95, 0.55, 0.3), 6, Kit.METAL)
    kit.lathe(Vector3(0, 20.6, 0), Vector3.UP, [[0, 1.4], [0.2, 4.6], [0.6, 5.6], [1.2, 5.9], [1.8, 5.6], [2.2, 4.6], [2.2, 0.0]], steel.lightened(0.15), 30, Kit.METAL)
    kit.lathe(Vector3(0, 21.7, 0), Vector3.UP, [[0, 5.92], [0.2, 5.92]], volt, 30, Kit.GLOW)
    i._pillar(Vector3(0, 21.7, 0), 5.4, 2.2)
    kit.lathe(Vector3(0, 22.8, 0), Vector3.UP, [[0, 0.7], [0.4, 0.4], [5.0, 0.08], [5.0, 0.0]], steel, 10, Kit.METAL)
    kit.ball(Vector3(0, 27.9, 0), Vector3.ONE * 0.45, volt, 12, 8, Kit.GLOW)
    i._pillar(Vector3(0, 25.0, 0), 0.4, 5.0)
    i._chest(Vector3(3.2, 22.8, 0), PI / 2.0)
    i._loot(Vector3(-3.0, 22.8, 1.2))
    i._chest(Vector3(0, 1.3, 3.7), 0.0)
    i._lift(Vector3(0, 0.05, -9.4), 25.5)
    i.rods.append(i._at * Vector3(0, 28.0, 0))
    # Pylônes : la foudre les frappe tour à tour
    for k in 8:
        var a := k * TAU / 8.0 + 0.3
        var p: Vector2 = c + Vector2.from_angle(a) * (20.0 if k % 2 else 28.0)
        on_ground(i, p.x, p.y, -a)
        kit = i._kit()
        kit.lathe(Vector3(0, -0.6, 0), Vector3.UP, [[0, 1.5], [0.9, 1.3], [0.9, 0.0]], Color(0.34, 0.36, 0.44), 12)
        i._pillar(Vector3(0, -0.1, 0), 1.35, 0.9)
        for s in 3:
            var b := s * TAU / 3.0
            kit.tube([Vector3(cos(b) * 1.0, 0.2, sin(b) * 1.0), Vector3(cos(b) * 0.25, 7.0, sin(b) * 0.25)], [0.11, 0.08], steel, 6, Kit.METAL)
        for y: float in [2.0, 3.8, 5.4]:
            kit.lathe(Vector3(0, y, 0), Vector3.UP, [[0, 1.0 - y * 0.09], [0.12, 1.06 - y * 0.09], [0.24, 1.0 - y * 0.09]], Color(0.95, 0.55, 0.3), 14, Kit.METAL)
        kit.ball(Vector3(0, 7.6, 0), Vector3.ONE * 0.72, steel.lightened(0.25), 16, 10, Kit.METAL)
        kit.lathe(Vector3(0, 7.5, 0), Vector3.UP, [[0, 0.75], [0.16, 0.75]], volt, 18, Kit.GLOW)
        i._pillar(Vector3(0, 4.0, 0), 0.75, 8.0)
        kit.lathe(Vector3(0, -0.02, 0), Vector3.UP, [[0.0, 3.6], [0.08, 3.5], [0.08, 3.3], [0.0, 3.2]], volt.darkened(0.2), 26, Kit.GLOW)
        i.rods.append(i._at * Vector3(0, 8.3, 0))
        if k % 2:
            i._loot(Vector3(2.4, 0.1, 0.5))
    # Vaisseau abattu
    var p: Vector2 = c + Vector2(-19.0, 12.0)
    i._at = Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.BACK, -0.16), Vector3(p.x, i.ground(p.x, p.y) - 0.1, p.y))
    var hull := Color(0.62, 0.66, 0.74)
    kit = i._kit()
    kit.loft([[Vector3(-8.5, 1.3, 0), 0.5, 0.7, hull.darkened(0.3)], [Vector3(-7.0, 1.5, 0), 1.5, 2.0, hull], [Vector3(-2.0, 1.9, 0), 2.1, 2.7, hull], [Vector3(3.0, 1.9, 0), 2.1, 2.7, hull.lightened(0.05)], [Vector3(6.0, 1.8, 0), 1.6, 2.0, Color(0.9, 0.42, 0.25)], [Vector3(7.4, 1.8, 0), 1.2, 1.6, hull.darkened(0.4)]], 16, Vector3.UP, Vector3.BACK, Kit.METAL)
    i._solid(Transform3D(Basis.IDENTITY, Vector3(-0.8, 1.8, 0)), Vector3(14.0, 3.4, 4.2))
    for s: float in [-1.0, 1.0]:
        kit.tube([Vector3(0.5, 2.2, s * 2.2), Vector3(2.0, 2.4, s * 5.6), Vector3(3.6, 2.5, s * (8.0 if s > 0.0 else 6.2))], [1.3, 1.0, 0.4], hull.darkened(0.08), 9, Kit.METAL, 0.18)
        i._solid(Transform3D(Basis(Vector3.UP, -s * 0.35), Vector3(1.6, 2.35, s * 4.6)), Vector3(2.0, 0.3, 5.4))
    kit.ball(Vector3(-6.2, 2.5, 0), Vector3(1.6, 0.9, 1.3), Color(0.12, 0.2, 0.32), 14, 9, Kit.METAL)
    i.flame(Vector3(7.6, 1.8, 0), 1.6)
    i._chest(Vector3(-1.0, 3.98, 0), 0.0)
    i._loot(Vector3(10.0, 1.7, 1.0))
    for q: Vector3 in [Vector3(1.4, 0, 8.6), Vector3(1.4, 0, -7.6)]:
        var box: Vector3 = Transform3D(Basis(Vector3.UP, 0.6), Vector3(p.x, 0, p.y)) * q
        on_ground(i, box.x, box.z, 0.6)
        i.block(Vector3(0, 0.55, 0), Vector3(1.7, 1.5, 1.7), Color(0.85, 0.6, 0.25), true, 0.08)
        i._kit().box(Vector3(0, 0.6, 0), Vector3(1.76, 0.25, 1.76), Color(0.16, 0.17, 0.22), 0.03)
    # Abris bétonnés
    for q: Array in [[20.0, 13.0, 2.3], [15.0, -21.0, -0.6]]:
        _bunker(i, c.x + q[0], c.y + q[1], q[2])
    on_ground(i, c.x - 14.0, c.y - 13.0, 0.7)
    shrine(i, volt, Color(0.42, 0.45, 0.55))
    for k in 20:
        var a := k * 2.4
        var q: Vector2 = c + Vector2.from_angle(a) * (12.0 + fmod(k * 2.1, 20.0))
        if _open(i, q, 5.0) and i._road(q) > 4.0:
            i.prop(["arbre_mort", "rocher", "cristal"][k % 3], q.x, i.ground(q.x, q.y) - 0.2, q.y, a, 0.8 + 0.5 * absf(sin(k)))
    i._pad(c.x + 11.0, i.ground(c.x + 11.0, c.y + 6.0) + 0.15, c.y + 6.0)


static func _bunker(i: Node3D, x: float, z: float, angle: float) -> void:
    var gray := Color(0.5, 0.52, 0.56)
    seat(i, x, z, angle, 9.0, 7.0)
    i._homes.append(Vector3(x, z, 5.6))
    i.block(Vector3(0, -1.8, 0), Vector3(8.7, 2.0, 6.7), gray.darkened(0.3))
    steps(i, Vector3(-2.6, 0.0, 3.5), 1.0, 2.2, gray.darkened(0.15))
    steps(i, Vector3(2.2, 0.0, -3.5), -1.0, 2.2, gray.darkened(0.15))
    i.block(Vector3(0, -0.45, 0), Vector3(9.0, 1.0, 7.0), gray.darkened(0.2), true, 0.06)
    i._wall(Vector3(-4.2, 0, 3.2), 8.4, 2.7, false, [[0.8, 1.6, 0.0, 2.2], [3.6, 3.8, 1.2, 1.9]], gray, gray.darkened(0.3))
    i._wall(Vector3(-4.2, 0, -3.2), 8.4, 2.7, false, [[5.6, 1.6, 0.0, 2.2]], gray, gray.darkened(0.3))
    for s: float in [-4.2, 4.2]:
        i._wall(Vector3(s, 0, -3.2), 6.4, 2.7, true, [[2.2, 2.0, 1.2, 1.9]], gray, gray.darkened(0.3))
    i.block(Vector3(0, 2.95, 0), Vector3(9.6, 0.5, 7.6), gray.darkened(0.08), true, 0.12)
    for k in 5:
        i._kit().box(Vector3(-3.6 + k * 1.8, 2.95, 3.82), Vector3(0.9, 0.3, 0.05), GOLD if k % 2 == 0 else Color(0.14, 0.14, 0.17))
    i._kit().tube([Vector3(3.0, 3.1, -2.0), Vector3(3.0, 6.5, -2.0)], [0.08, 0.04], gray.darkened(0.4), 6, Kit.METAL)
    i.block(Vector3(-2.8, 0.55, -1.6), Vector3(1.4, 1.0, 1.0), Color(0.34, 0.42, 0.34), true, 0.05)
    i._chest(Vector3(3.2, 0.06, 1.6), PI)
    i._loot(Vector3(-0.4, 0.06, 0.2))


# ---------- Observatoire ----------

static func stars(i: Node3D) -> void:
    var c: Vector2 = i.STARS
    var stone := Color(0.42, 0.48, 0.66)
    var pale := Color(0.72, 0.78, 0.92)
    # Rotonde ouverte sur trois côtés
    i.place(c.x, 0.0, c.y)
    var kit: Kit = i._kit()
    kit.lathe(Vector3(0, -0.6, 0), Vector3.UP, [[0, 11.4], [0.75, 11.2], [0.75, 10.4], [1.0, 10.3], [1.0, 0.0]], stone.darkened(0.15), 36)
    i._pillar(Vector3(0, -0.25, 0), 11.2, 0.8)
    i._pillar(Vector3(0, 0.0, 0), 10.3, 0.8)
    var n := 18
    for k in n:
        if k % 6 == 0:
            continue
        var a := k * TAU / n
        var local := Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 9.0, 2.9, sin(a) * 9.0))
        kit.xf = i._at * local
        kit.box(Vector3.ZERO, Vector3(0.7, 5.0, 3.2), pale.darkened(0.06 * (k % 2)), 0.05)
        kit.box(Vector3(0.38, 0.2, 0), Vector3(0.05, 2.2, 0.7), Color(1.0, 0.86, 0.5), 0.0, Kit.GLOW)
        kit.xf = i._at
        i._solid(local, Vector3(0.7, 5.0, 3.2))
    kit.lathe(Vector3(0, 5.3, 0), Vector3.UP, [[0, 9.2], [0.15, 11.0], [0.55, 11.0], [0.55, 0.0]], stone, 36)
    kit.lathe(Vector3(0, 5.3, 0), Vector3.UP, [[0.0, 0.0], [0.0, 9.2]], stone.darkened(0.25), 36)
    i._pillar(Vector3(0, 5.6, 0), 10.9, 0.5)
    # Coupole et lunette
    kit.lathe(Vector3(0, 5.8, 0), Vector3.UP, [[0, 8.0], [0.9, 8.0], [1.0, 7.8], [2.8, 7.3], [4.6, 6.2], [6.2, 4.5], [7.2, 2.6], [7.6, 0.0]], Color(0.25, 0.42, 0.62), 32, Kit.METAL)
    kit.lathe(Vector3(0, 6.5, 0), Vector3.UP, [[0, 8.04], [0.2, 8.04]], GOLD, 32, Kit.GLOW)
    for k in 8:
        var a := k * TAU / 8.0 + 0.2
        var rib := []
        for q: Vector2 in [Vector2(8.05, 6.8), Vector2(7.35, 8.6), Vector2(6.25, 10.4), Vector2(4.55, 12.0), Vector2(2.6, 13.05), Vector2(0.3, 13.45)]:
            rib.append(Vector3(cos(a) * q.x, q.y, sin(a) * q.x))
        kit.tube(rib, [0.14, 0.14, 0.14, 0.13, 0.12, 0.1], GOLD.darkened(0.2), 6, Kit.METAL)
    i._pillar(Vector3(0, 7.6, 0), 7.7, 3.8)
    i._pillar(Vector3(0, 10.4, 0), 5.8, 2.8)
    i._cone(Vector3(0, 12.6, 0), 4.6, 1.8)
    var aim := Vector3(0.62, 0.72, 0.3).normalized()
    var eye := Vector3(1.2, 9.4, 0.5)
    kit.lathe(eye, aim, [[0, 1.5], [7.0, 1.5], [7.0, 1.75], [8.2, 1.75], [8.2, 1.35], [12.0, 1.35], [12.0, 1.6], [12.8, 1.6], [12.8, 1.3], [12.4, 1.2]], pale, 22, Kit.METAL)
    kit.lathe(eye + aim * 12.45, aim, [[0, 1.25], [0.05, 0.0]], Color(0.45, 0.75, 1.0), 20, Kit.GLOW)
    beam(i, eye + aim * 5.0, eye + aim * 12.6, 2.2)
    i.relic_spots.append(Vector3(c.x, 0.42, c.y))
    kit.lathe(Vector3(0, 0.4, 0), Vector3.UP, [[0, 2.0], [0.02, 1.95], [0.02, 1.8], [0.0, 1.75]], Color(0.6, 0.8, 1.0), 28, Kit.GLOW)
    for k in 12:
        # Carte du ciel gravée au sol
        var a := k * 2.4
        var r := 2.6 + fmod(k * 1.9, 4.6)
        kit.lathe(Vector3(cos(a) * r, 0.4, sin(a) * r), Vector3.UP, [[0, 0.16], [0.02, 0.0]], Color(1.0, 0.95, 0.75), 8, Kit.GLOW)
    i._chest(Vector3(-6.6, 0.4, 1.6), PI / 2.0)
    i._chest(Vector3(5.6, 0.4, -4.6), 3.8)
    i._loot(Vector3(-2.0, 0.4, 6.4))
    i._lift(Vector3(-13.6, 0.05, 3.0), 8.5)
    i._loot(Vector3(-9.2, 5.86, -3.2))
    i._chest(Vector3(9.3, 5.86, 2.4), -PI / 2.0)
    # Planétaire géant : les astres tournent au-dessus de la place
    var o := c + Vector2(24.0, -9.0)
    on_ground(i, o.x, o.y)
    kit = i._kit()
    kit.lathe(Vector3(0, -0.6, 0), Vector3.UP, [[0, 6.6], [0.75, 6.4], [0.75, 0.0]], stone.darkened(0.1), 32)
    i._pillar(Vector3(0, -0.2, 0), 6.4, 0.7)
    for r: float in [2.4, 3.9, 5.5]:
        kit.lathe(Vector3(0, 0.15, 0), Vector3.UP, [[0, r + 0.06], [0.02, r], [0.0, r - 0.06]], GOLD, 32, Kit.GLOW)
    kit.lathe(Vector3(0, 0.1, 0), Vector3.UP, [[0, 0.8], [0.3, 0.5], [5.4, 0.28], [5.4, 0.0]], GOLD.darkened(0.25), 14, Kit.METAL)
    i._pillar(Vector3(0, 2.8, 0), 0.5, 5.6)
    kit.ball(Vector3(0, 7.0, 0), Vector3.ONE * 1.5, Color(1.0, 0.84, 0.42), 22, 14, Kit.GLOW)
    var paints := [Color(0.9, 0.5, 0.35), Color(0.45, 0.75, 0.95), Color(0.85, 0.75, 0.55), Color(0.6, 0.5, 0.95)]
    for k in 4:
        var arm := Kit.new()
        var r := 3.2 + k * 1.5
        var size := 0.45 + (k % 3) * 0.28
        arm.tube([Vector3.ZERO, Vector3(r, 0, 0)], [0.08, 0.05], GOLD.darkened(0.2), 6, Kit.METAL)
        arm.ball(Vector3(r, 0.0, 0), Vector3.ONE * size, paints[k], 16, 12)
        if k == 2:
            arm.lathe(Vector3(r, 0, 0), Vector3(0.25, 1.0, 0.1).normalized(), [[0, size * 1.35], [0.03, size * 1.9], [0.0, size * 1.95], [-0.03, size * 1.35]], Color(0.95, 0.85, 0.65), 26)
        i.spinner(arm, i._at * Vector3(0, 6.2 + (k % 2) * 0.9, 0), Vector3(0, k * 1.7, 0), Vector3(0, 0.55 - k * 0.11, 0))
    i._loot(Vector3(3.0, 0.16, 2.0))
    i._chest(Vector3(-3.4, 0.16, -1.8), 0.9)
    # Pierres dressées gravées de constellations
    for k in 7:
        var a := k * 0.5 + 1.9
        var p: Vector2 = c + Vector2.from_angle(a) * (20.0 + (k % 2) * 3.0)
        if i._road(p) < 4.0:
            continue
        on_ground(i, p.x, p.y, -a, -0.4)
        var h := 3.6 + absf(sin(k * 2.1)) * 2.2
        i.block(Vector3(0, h / 2.0, 0), Vector3(1.0, h, 2.3), stone, true, 0.18)
        for q in 5:
            i._kit().box(Vector3(-0.52, h * (0.25 + q * 0.14), sin(q * 2.3 + k) * 0.75), Vector3(0.05, 0.14, 0.14), Color(0.75, 0.9, 1.0), 0.0, Kit.GLOW)
        loot_low(i, Vector3(-2.0, 0, 0))
    for q: Array in [[14.0, 20.0, -2.4, 3.6], [-3.0, -23.0, 0.1, 3.4]]:
        dome(i, c.x + q[0], c.y + q[1], q[2], q[3], Color(0.5, 0.58, 0.78), Color(0.3, 0.36, 0.54))
    i._pad(c.x + 13.0, i.ground(c.x + 13.0, c.y - 20.0) + 0.15, c.y - 20.0)


# ---------- Haltes entre les grands lieux ----------

static func wayside(i: Node3D) -> void:
    # Camps, montgolfières, oasis, cabanes perchées… chaque milieu a les siens
    for q: Array in [[60.0, -28.0, 0.4, Color(0.92, 0.4, 0.3)], [-28.0, -52.0, 1.9, Color(0.3, 0.6, 0.9)], [128.0, 150.0, 2.2, Color(1.0, 0.76, 0.25)], [-148.0, 85.0, 0.9, Color(0.65, 0.4, 0.85)]]:
        _balloon(i, q[0], q[1], q[2], q[3])
    for q: Array in [[236.0, 10.0], [170.0, 118.0]]:
        _oasis(i, q[0], q[1])
    for q: Array in [[-82.0, -112.0, 0.3], [-155.0, -92.0, 1.4], [-88.0, -48.0, 2.4]]:
        _treehouse(i, q[0], q[1], q[2])
    for q: Array in [[-240.0, 128.0, 0.6], [-176.0, 212.0, 2.0]]:
        _stilts(i, q[0], q[1], q[2])
    for q: Array in [[-30.0, -215.0, 2.6], [62.0, -222.0, -0.5], [-8.0, -118.0, 0.2]]:
        dome(i, q[0], q[1], q[2], 3.4, Color(0.93, 0.97, 1.0), Color(0.64, 0.8, 0.93))
        campfire(i, q[0] + sin(q[2]) * 9.5, q[1] + cos(q[2]) * 9.5)
    for q: Array in [[-178.0, -168.0, 0.8], [-205.0, -72.0, -0.6]]:
        _hall(i, q[0], q[1], q[2])
    for q: Array in [[-168.0, 62.0, 0.4], [-236.0, 48.0, 1.2], [-205.0, -20.0, 2.2]]:
        _gate(i, q[0], q[1], q[2])
    for q: Array in [[222.0, -90.0, 1.0], [202.0, -168.0, -1.2]]:
        _bunker(i, q[0], q[1], q[2])
    for q: Array in [[-20.0, 232.0, 0.6], [112.0, 262.0, -0.9], [96.0, 180.0, 1.9]]:
        _beach_hut(i, q[0], q[1], q[2])
    for q: Array in [[218.0, 226.0, 1.0], [196.0, 172.0, 2.5]]:
        dome(i, q[0], q[1], q[2], 3.4, Color(0.78, 0.66, 0.9), Color(0.5, 0.38, 0.66))
    for q: Array in [[-262.0, 40.0, 0.4], [-248.0, -62.0, 2.0]]:
        dome(i, q[0], q[1], q[2], 3.4, Color(0.5, 0.58, 0.78), Color(0.3, 0.36, 0.54))
    for q: Array in [[-140.0, 205.0, 0.4], [-52.0, 292.0, 1.4], [30.0, 92.0, 0.0], [84.0, -128.0, 2.0]]:
        var tint: Color = [Color(0.36, 0.5, 0.55), Color(0.62, 0.42, 0.36), Color(0.85, 0.45, 0.3), Color(0.5, 0.4, 0.8)][int(absf(q[0])) % 4]
        tent(i, q[0], q[1], q[2], tint)
        i._loot(Vector3(0, 0.08, 0.2))
        tent(i, q[0] + 5.0, q[1] + 1.5, q[2] + 1.3, tint.lightened(0.15))
        i._chest(Vector3(0, 0.07, -0.4), 0.0)
        campfire(i, q[0] + 2.2, q[1] + 5.0)


static func _balloon(i: Node3D, x: float, z: float, angle: float, tint: Color) -> void:
    on_ground(i, x, z, angle)
    var wicker := Color(0.62, 0.43, 0.26)
    i.block(Vector3(0, 0.12, 0), Vector3(3.4, 0.24, 3.4), wicker.darkened(0.2), true, 0.04)
    i.block(Vector3(0, 0.75, -1.6), Vector3(3.4, 1.1, 0.2), wicker, true, 0.05)
    for s: float in [-1.0, 1.0]:
        i.block(Vector3(s * 1.6, 0.75, 0), Vector3(0.2, 1.1, 3.4), wicker, true, 0.05)
        i.block(Vector3(s * 1.15, 0.75, 1.6), Vector3(1.1, 1.1, 0.2), wicker, true, 0.05)
        for t: float in [-1.0, 1.0]:
            i._kit().tube([Vector3(s * 1.5, 1.2, t * 1.5), Vector3(s * 1.9, 5.2, t * 1.9)], [0.05, 0.04], Color(0.85, 0.8, 0.65), 5)
    i.block(Vector3(0, 3.3, 0), Vector3(0.9, 0.4, 0.9), Color(0.3, 0.31, 0.36), false, 0.08, Kit.METAL)
    i.flame(Vector3(0, 3.5, 0), 1.1)
    var kit: Kit = i._kit()
    # Douze fuseaux colorés
    var n := 12
    var part: Variant = kit.part(Kit.MATTE)
    var shape := [Vector2(1.5, 5.0), Vector2(3.4, 7.2), Vector2(5.0, 10.0), Vector2(5.6, 13.0), Vector2(5.0, 15.8), Vector2(3.3, 17.8), Vector2(1.4, 18.7), Vector2(0.0, 18.9)]
    for k in n:
        var c := tint if k % 2 else Color(0.97, 0.94, 0.86)
        for r in shape.size() - 1:
            var ids := []
            for q: Array in [[k, r], [k + 1, r], [k + 1, r + 1], [k, r + 1]]:
                var a: float = q[0] * TAU / n
                var s: Vector2 = shape[q[1]]
                var low: Vector2 = shape[maxi(0, q[1] - 1)]
                var high: Vector2 = shape[mini(shape.size() - 1, q[1] + 1)]
                var slope := (high - low).normalized()
                ids.append(kit.vert(part, Vector3(cos(a) * s.x, s.y, sin(a) * s.x), Vector3(cos(a) * slope.y, -slope.x, sin(a) * slope.y).normalized(), c))
            var mid := Vector3(cos((k + 0.5) * TAU / n), 0.0, sin((k + 0.5) * TAU / n))
            kit.tri(part, ids[0], ids[1], ids[2], mid)
            kit.tri(part, ids[0], ids[2], ids[3], mid)
    var ball := SphereShape3D.new()
    ball.radius = 5.4
    var node := CollisionShape3D.new()
    node.shape = ball
    node.position = i._at * Vector3(0, 13.0, 0)
    i._body.add_child(node)
    i._chest(Vector3(0, 0.25, -0.8), 0.0)
    i._at = i._at * Transform3D(Basis.IDENTITY, Vector3(0, 0, 5.2))
    var foot: Vector3 = i._at.origin
    i.place(foot.x, i.ground(foot.x, foot.z) + 0.1, foot.z)
    i._loot(Vector3.ZERO)


static func _oasis(i: Node3D, x: float, z: float) -> void:
    on_ground(i, x, z, 0.0, 0.0)
    i._homes.append(Vector3(x, z, 6.5))
    i._kit().lathe(Vector3(0, -0.5, 0), Vector3.UP, [[0, 6.4], [0.62, 5.6], [0.72, 4.9], [0.62, 4.5]], Color(0.98, 0.88, 0.62), 26)
    i._kit().lathe(Vector3(0, 0.16, 0), Vector3.UP, [[0, 4.7], [0.01, 3.0, Color(0.1, 0.5, 0.62)], [0.01, 0.0]], Color(0.3, 0.8, 0.82), 26, Kit.METAL)
    i._pillar(Vector3(0, -0.35, 0), 5.4, 1.0)
    for k in 7:
        var a := k * TAU / 7.0 + 0.4
        i.prop("palmier" if k % 3 else "buisson", x + cos(a) * 5.9, i.ground(x + cos(a) * 5.9, z + sin(a) * 5.9) - 0.1, z + sin(a) * 5.9, a, 0.8 + 0.1 * (k % 3))
    tent(i, x + 9.5, z + 2.0, 1.2, Color(0.85, 0.36, 0.3))
    i._chest(Vector3(0, 0.07, -0.6), 0.0)
    on_ground(i, x - 8.0, z - 3.0)
    i._loot(Vector3.ZERO)


static func _treehouse(i: Node3D, x: float, z: float, angle: float) -> void:
    var base: float = i.ground(x, z)
    i.place(x, base, z, angle)
    i._homes.append(Vector3(x, z, 5.5))
    var bark := Color(0.4, 0.28, 0.2)
    var wood := Color(0.6, 0.42, 0.27)
    var leaf := Color(0.17, 0.44, 0.3)
    limb(i, [Vector3(0, -0.6, 0), Vector3(0.1, 5.0, 0), Vector3(-0.1, 11.0, 0.1), Vector3(0, 15.0, 0)], [1.3, 0.95, 0.8, 0.35], bark, Kit.MATTE, 11)
    for k in 5:
        var a := k * TAU / 5.0
        i._kit().tube([Vector3(cos(a) * 0.7, 0.7, sin(a) * 0.7), Vector3(cos(a) * 2.2, -0.3, sin(a) * 2.2)], [0.45, 0.12], bark.darkened(0.1), 7)
        i._kit().tube([Vector3(cos(a) * 0.6, 11.5, sin(a) * 0.6), Vector3(cos(a) * 3.0, 13.6, sin(a) * 3.0)], [0.35, 0.15], bark, 7)
        i._kit().ball(Vector3(cos(a) * 3.2, 14.6 + (k % 2) * 0.7, sin(a) * 3.2), Vector3(2.6, 1.9, 2.6), leaf.lightened(0.05 * (k % 3)), 12, 8)
        i._kit().tube([Vector3(cos(a + 0.6) * 0.8, 4.3, sin(a + 0.6) * 0.8), Vector3(cos(a + 0.6) * 3.1, 6.2, sin(a + 0.6) * 3.1)], [0.17, 0.15], bark, 6)
    i._kit().ball(Vector3(0, 16.2, 0), Vector3(3.0, 2.1, 3.0), leaf.lightened(0.08), 12, 8)
    # Plateforme percée par le tronc, garde-corps et toit
    for s: float in [-1.0, 1.0]:
        i.block(Vector3(s * 2.45, 6.4, 0), Vector3(3.1, 0.26, 8.0), wood, true, 0.03)
        i.block(Vector3(0, 6.4, s * 2.45), Vector3(1.8, 0.26, 3.1), wood.lightened(0.06), true, 0.03)
        i.block(Vector3(s * 3.9, 7.1, 0), Vector3(0.16, 0.9, 8.0), wood.darkened(0.15), true, 0.03)
        for t: float in [-3.6, 3.6]:
            i._kit().tube([Vector3(s * 3.7, 6.5, t), Vector3(s * 3.4, 9.6, t * 0.92)], [0.12, 0.1], bark, 6)
        var local := Transform3D(Basis(Vector3.BACK, -s * 0.5), Vector3(s * 2.35, 10.0, 0))
        i._kit().xf = i._at * local
        var kit: Kit = i._kit()
        kit.xf = i._at * local
        kit.box(Vector3.ZERO, Vector3(5.0, 0.2, 8.6), Color(0.34, 0.5, 0.38), 0.04)
        for k in 5:
            kit.box(Vector3(-2.0 + k, 0.13, 0), Vector3(0.12, 0.08, 8.62), Color(0.26, 0.4, 0.32))
        kit.xf = i._at
        i._solid(local, Vector3(5.0, 0.24, 8.6))
    i.block(Vector3(0, 7.1, -3.9), Vector3(8.0, 0.9, 0.16), wood.darkened(0.15), true, 0.03)
    i.kit_lamp(Vector3(1.3, 8.0, 3.6))
    i._chest(Vector3(-2.4, 6.54, -2.4), 0.0)
    i._loot(Vector3(2.4, 6.54, 0.5))
    var foot: Vector3 = i._at * Vector3(0, 0, 6.6)
    var top := base + 6.5
    i.place(foot.x, i.ground(foot.x, foot.z) + 0.1, foot.z)
    i._lift(Vector3.ZERO, top + 1.9 - i._at.origin.y)


static func _stilts(i: Node3D, x: float, z: float, angle: float) -> void:
    on_ground(i, x, z, angle)
    i._homes.append(Vector3(x, z, 6.0))
    var wood := Color(0.42, 0.33, 0.27)
    i.block(Vector3(0, 2.4, 0), Vector3(7.4, 0.24, 6.4), wood.lightened(0.12), true, 0.03)
    for s: float in [-1.0, 1.0]:
        for t: float in [-1.0, 1.0]:
            i.block(Vector3(s * 3.3, 2.0, t * 2.8), Vector3(0.32, 6.6, 0.32), wood, true, 0.04)
    i._wall(Vector3(-3.0, 2.5, -2.6), 6.0, 2.6, false, [[2.3, 1.4, 0.8, 1.9]], wood.lightened(0.05), wood.darkened(0.2))
    for s: float in [-3.0, 3.0]:
        i._wall(Vector3(s, 2.5, -2.6), 3.6, 2.6, true, [[1.2, 1.2, 0.8, 1.9]], wood.lightened(0.05), wood.darkened(0.2))
    for s: float in [-1.0, 1.0]:
        var local := Transform3D(Basis(Vector3.BACK, -s * 0.42), Vector3(s * 2.05, 6.0, 0))
        var kit: Kit = i._kit()
        kit.xf = i._at * local
        kit.box(Vector3.ZERO, Vector3(4.6, 0.22, 7.2), Color(0.34, 0.42, 0.36), 0.04)
        kit.xf = i._at
        i._solid(local, Vector3(4.6, 0.24, 7.2))
    for k in 14:
        i.block(Vector3(0, 2.2 - k * 0.42, 3.5 + k * 0.5), Vector3(2.0, 0.3, 0.75), wood.lightened(0.18), true, 0.02)
    i.kit_lamp(Vector3(1.5, 4.4, 1.2))
    i._chest(Vector3(-1.8, 2.52, -1.4), 0.3)
    i._loot(Vector3(1.6, 2.52, -1.0))
    for k in 5:
        var a := k * 1.3
        i.prop("champignon", x + cos(a) * 7.5, i.ground(x + cos(a) * 7.5, z + sin(a) * 7.5) - 0.05, z + sin(a) * 7.5, a, 1.4)


# Porte ancienne et ses marches, coffres gardés par deux sentinelles de pierre.
static func _gate(i: Node3D, x: float, z: float, angle: float) -> void:
    var stone := Color(0.8, 0.73, 0.6)
    seat(i, x, z, angle, 10.0, 5.0)
    i._homes.append(Vector3(x, z, 6.0))
    i.block(Vector3(0, -0.35, 0), Vector3(10.0, 1.0, 5.0), stone.darkened(0.12), true, 0.08)
    i.block(Vector3(0, -1.8, 0), Vector3(9.6, 2.0, 4.7), stone.darkened(0.25))
    for s: float in [-1.0, 1.0]:
        steps(i, Vector3(0, 0.1, s * 2.5), s, 3.6, stone.darkened(0.08))
    for s: float in [-1.0, 1.0]:
        i.block(Vector3(s * 3.0, 3.1, 0), Vector3(1.7, 6.0, 1.9), stone, true, 0.14)
        i.block(Vector3(s * 3.0, 0.6, 0), Vector3(2.2, 0.8, 2.4), stone.darkened(0.08), true, 0.12)
        i._kit().box(Vector3(s * 3.0, 3.6, 0.98), Vector3(0.5, 1.7, 0.05), Color(1.0, 0.75, 0.35), 0.0, Kit.GLOW)
        # Sentinelle
        i.block(Vector3(s * 4.6, 1.0, 1.7), Vector3(0.9, 1.7, 0.8), stone.darkened(0.18), true, 0.16)
        i._kit().ball(Vector3(s * 4.6, 2.25, 1.72), Vector3(0.42, 0.52, 0.42), stone.darkened(0.12), 10, 8)
        i._kit().box(Vector3(s * 4.6, 2.3, 2.1), Vector3(0.44, 0.07, 0.08), Color(1.0, 0.75, 0.35), 0.0, Kit.GLOW)
    i.block(Vector3(0, 6.5, 0), Vector3(9.4, 1.0, 2.5), stone, true, 0.16)
    i.block(Vector3(0, 7.3, 0), Vector3(6.4, 0.7, 2.1), stone.darkened(0.06), true, 0.14)
    i._kit().lathe(Vector3(0, 6.5, 1.26), Vector3.BACK, [[0, 0.42], [0.04, 0.36], [0.04, 0.0]], Color(1.0, 0.75, 0.35), 16, Kit.GLOW)
    i._chest(Vector3(1.4, 0.15, -1.3), 0.3)
    i._chest(Vector3(-1.4, 0.15, -1.3), -0.3)
    i._loot(Vector3(0, 0.15, 0.9))


static func _beach_hut(i: Node3D, x: float, z: float, angle: float) -> void:
    on_ground(i, x, z, angle, 0.1)
    i._homes.append(Vector3(x, z, 5.6))
    var bamboo := Color(0.84, 0.7, 0.44)
    var straw := Color(0.9, 0.76, 0.46)
    i.block(Vector3(0, -0.1, 0), Vector3(7.0, 0.5, 6.0), bamboo.darkened(0.15), true, 0.05)
    i.block(Vector3(0, 0.75, 2.2), Vector3(5.0, 1.1, 0.6), Color(0.25, 0.62, 0.66), true, 0.06)
    i.block(Vector3(0, 1.35, 2.25), Vector3(5.6, 0.12, 0.9), bamboo, true, 0.03)
    for s: float in [-1.0, 1.0]:
        for t: float in [-1.0, 1.0]:
            limb(i, [Vector3(s * 3.0, 0.1, t * 2.5), Vector3(s * 2.9, 3.4, t * 2.4)], [0.16, 0.13], bamboo)
    var kit: Kit = i._kit()
    for k in 3:
        kit.lathe(Vector3(0, 3.0 + k * 0.75, 0), Vector3.UP, [[0.0, 5.0 - k * 1.35], [0.35, 4.6 - k * 1.35], [1.5, 1.0 - k * 0.3], [1.5, 0.0]], straw.darkened(0.06 * k), 18)
    i._cone(Vector3(0, 4.4, 0), 4.8, 2.9)
    for k in 4:
        kit.ball(Vector3(-1.8 + k * 1.2, 1.55, 2.25), Vector3(0.16, 0.2, 0.16), Color.from_hsv(0.05 + k * 0.12, 0.7, 1.0), 8, 6)
    i._chest(Vector3(-1.8, 0.16, -1.4), 0.4)
    i._loot(Vector3(1.6, 0.16, -0.6))
    for k in 3:
        var a := k * 2.0 + angle
        i.prop("palmier", x + cos(a) * 7.0, i.ground(x + cos(a) * 7.0, z + sin(a) * 7.0) - 0.1, z + sin(a) * 7.0, a, 1.0)
