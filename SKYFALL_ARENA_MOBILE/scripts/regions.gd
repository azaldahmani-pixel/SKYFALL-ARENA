extends RefCounted
# Les régions ajoutées avec la grande carte. « i » est l'île (island.gd).

const Kit := preload("res://scripts/kit.gd")
const CYAN := Color(0.25, 0.9, 1.0)
const PINK := Color(1.0, 0.35, 0.75)
const GOLD := Color(1.0, 0.78, 0.25)
const WHITE := Color(0.9, 0.92, 0.95)


static func on_ground(i: Node3D, x: float, z: float, angle := 0.0, up := 0.0) -> void:
    i.place(x, i.ground(x, z) + up, z, angle)


# ---------- Arène Céleste ----------

static func arena(i: Node3D) -> void:
    var c: Vector2 = i.ARENA
    i.place(c.x, 0.05, c.y)
    var kit: Kit = i._kit()
    kit.lathe(Vector3(0, -0.2, 0), Vector3.UP, [[0, 16.6], [0.25, 16.6], [0.25, 0.0]], Color(0.86, 0.74, 0.5), 44)
    i._pillar(Vector3(0, -0.45, 0), 16.6, 1.0)
    kit.lathe(Vector3(0, 0.05, 0), Vector3.UP, [[0, 9.0], [0.03, 8.7], [0.03, 8.5]], GOLD, 40, Kit.GLOW)
    # Gradins en arc, coupés par quatre entrées
    var n := 24
    for s in n:
        if s % 6 == 0:
            continue
        var a := s * TAU / n
        for k in 6:
            var r := 18.0 + k * 1.5
            var h := 0.75 * (k + 1)
            i._at = Transform3D(Basis(Vector3.UP, -a), Vector3(c.x + cos(a) * r, 0.0, c.y + sin(a) * r))
            i.block(Vector3(0, h / 2.0, 0), Vector3(1.55, h, 2.0 * tan(PI / n) * (r + 0.8)), Color(0.78, 0.82, 0.9) if (s / 2 + k) % 2 else Color(0.2, 0.42, 0.85))
        if s % 6 == 3:
            # Mâts lumineux et bannières
            i._at = Transform3D(Basis(Vector3.UP, -a), Vector3(c.x + cos(a) * 27.5, 0.0, c.y + sin(a) * 27.5))
            i.block(Vector3(0, 6.5, 0), Vector3(0.6, 13.0, 0.6), Color(0.2, 0.26, 0.4), true, 0.08)
            i.block(Vector3(-0.5, 12.6, 0), Vector3(0.5, 1.6, 4.4), Color(0.2, 0.26, 0.4), true, 0.08)
            i.block(Vector3(-0.8, 12.6, 0), Vector3(0.08, 1.2, 4.0), Color(1, 0.97, 0.85), false, 0.0, Kit.GLOW)
            i.block(Vector3(-0.4, 7.8, 0), Vector3(0.08, 5.0, 1.8), [PINK, CYAN, GOLD, Color(0.6, 0.4, 1)][s / 6], false)
    for k in 4:
        var a := k * TAU / 4.0
        i._at = Transform3D(Basis(Vector3.UP, -a), Vector3(c.x + cos(a) * 25.5, 0.0, c.y + sin(a) * 25.5))
        for side: float in [-2.6, 2.6]:
            i.block(Vector3(0, 2.8, side), Vector3(1.0, 5.6, 1.0), Color(0.9, 0.92, 0.96), true, 0.1)
        i.block(Vector3(0, 5.9, 0), Vector3(1.3, 0.9, 6.6), Color(0.9, 0.92, 0.96), true, 0.12)
        i.block(Vector3(0, 5.9, 0), Vector3(1.4, 0.3, 5.0), CYAN, false, 0.0, Kit.GLOW)
    # Podium central et abris
    i.place(c.x, 0.1, c.y)
    i.block(Vector3(0, 0.35, 0), Vector3(5.0, 0.7, 5.0), Color(0.9, 0.92, 0.96), true, 0.1)
    i.block(Vector3(0, 1.0, 0), Vector3(3.0, 0.6, 3.0), Color(0.25, 0.45, 0.9), true, 0.1)
    i._chest(Vector3(0, 1.3, 0))
    for k in 4:
        var a := k * TAU / 4.0 + 0.78
        i._at = Transform3D(Basis(Vector3.UP, -a), Vector3(c.x + cos(a) * 11.5, 0.1, c.y + sin(a) * 11.5))
        i.block(Vector3(0, 0.8, 0), Vector3(0.7, 1.6, 4.0), [Color(0.85, 0.3, 0.35), Color(0.25, 0.5, 0.9)][k % 2], true, 0.12)
        i._loot(Vector3(-1.6, 0, 0))
        i._at = Transform3D(Basis(Vector3.UP, -a), Vector3(c.x + cos(a) * 24.7, 4.5, c.y + sin(a) * 24.7))
        if k % 2 == 0:
            i._chest(Vector3(0.8, 0, 0), PI / 2.0)
        else:
            i._loot(Vector3(0.8, 0, 0))
    # Anneau holographique au-dessus du terrain
    i.place(c.x, 15.0, c.y)
    var path := []
    var radii := []
    for s in 33:
        path.append(Vector3(cos(s * TAU / 32.0) * 7.0, sin(s * TAU / 16.0) * 0.7, sin(s * TAU / 32.0) * 7.0))
        radii.append(0.18)
    i._kit().tube(path, radii, CYAN, 6, Kit.GLOW)


# ---------- Parc Néon ----------

static func park(i: Node3D) -> void:
    var c: Vector2 = i.PARK
    var steel := Color(0.24, 0.28, 0.42)
    # Grande roue
    on_ground(i, c.x - 12.0, c.y - 10.0, 0.5)
    for s: float in [-1.7, 1.7]:
        for t: float in [-1.0, 1.0]:
            var from := Vector3(t * 4.5, 0, s)
            var to := Vector3(0, 13.0, s)
            i._kit().tube([from, to], [0.32, 0.26], steel, 8, Kit.METAL)
            var mid := (from + to) / 2.0
            i._solid(Transform3D(Basis(Vector3.BACK, t * atan2(4.5, 13.0)), mid), Vector3(0.6, from.distance_to(to), 0.6))
    i.block(Vector3(0, 0.25, 0), Vector3(11.0, 0.7, 5.0), Color(0.75, 0.78, 0.86), true, 0.08)
    i._chest(Vector3(0, 0.6, 0))
    var wheel := Kit.new()
    for z: float in [-1.0, 1.0]:
        for r: Array in [[10.0, 0.18, PINK], [8.6, 0.12, CYAN]]:
            var path := []
            var radii := []
            for s in 37:
                path.append(Vector3(cos(s * TAU / 36.0) * r[0], sin(s * TAU / 36.0) * r[0], z))
                radii.append(r[1])
            wheel.tube(path, radii, r[2], 6, Kit.GLOW)
        for s in 10:
            var a := s * TAU / 10.0
            wheel.tube([Vector3(0, 0, z), Vector3(cos(a), sin(a), 0) * 10.0 + Vector3(0, 0, z)], [0.1, 0.07], WHITE, 5, Kit.METAL)
    wheel.lathe(Vector3(0, 0, -1.9), Vector3.BACK, [[0, 0.0], [0, 0.8], [3.8, 0.8], [3.8, 0.0]], GOLD, 14, Kit.METAL)
    var turning := MeshInstance3D.new()
    turning.mesh = wheel.commit()
    turning.transform = i._at * Transform3D(Basis.IDENTITY, Vector3(0, 13.0, 0))
    turning.set_meta("tour", Vector3(0, 0, 0.16))
    i.add_child(turning)
    i._spinners.append(turning)
    for s in 10:
        var cabin := Kit.new()
        var paint := Color.from_hsv(s * 0.1, 0.62, 0.95)
        cabin.box(Vector3(0, -1.5, 0), Vector3(1.5, 0.7, 1.5), paint, 0.1)
        cabin.box(Vector3(0, -0.3, 0), Vector3(1.7, 0.2, 1.7), paint.darkened(0.2), 0.05)
        for x: float in [-0.65, 0.65]:
            cabin.box(Vector3(x, -0.8, 0), Vector3(0.1, 1.0, 0.1), WHITE)
        var node := MeshInstance3D.new()
        node.mesh = cabin.commit()
        node.position = Vector3(cos(s * TAU / 10.0), sin(s * TAU / 10.0), 0) * 10.0
        turning.add_child(node)
    # Montagnes russes : on peut courir sur les rails
    i.place(c.x, i.ground(c.x, c.y), c.y)
    var points: Array[Vector3] = []
    for s in 57:
        var a := s * TAU / 56.0
        var r := 21.0 + sin(a * 3.0) * 4.0
        points.append(Vector3(cos(a) * r, maxf(0.35, 4.2 + sin(a * 2.0 + 0.6) * 4.6), sin(a) * r))
    for s in 56:
        var a: Vector3 = points[s]
        var b: Vector3 = points[s + 1]
        var mid := (a + b) / 2.0
        var xf := Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP), mid)
        var kit: Kit = i._kit()
        kit.xf = i._at * xf
        var length := a.distance_to(b) + 0.15
        kit.box(Vector3.ZERO, Vector3(1.5, 0.12, length), Color(0.35, 0.38, 0.52))
        for x: float in [-0.7, 0.7]:
            kit.box(Vector3(x, 0.16, 0), Vector3(0.12, 0.16, length), PINK if s % 8 < 4 else CYAN, 0.0, Kit.GLOW)
        kit.xf = i._at
        i._solid(xf, Vector3(1.6, 0.25, length))
        if s % 4 == 0 and a.y > 1.5:
            i.block(Vector3(a.x, a.y / 2.0 - 0.4, a.z), Vector3(0.3, a.y + 0.6, 0.3), steel)
    # Chapiteaux
    for q: Array in [[9.0, -9.0, Color(0.95, 0.3, 0.4)], [10.0, 8.0, Color(0.3, 0.55, 1.0)], [-8.0, 11.0, Color(1.0, 0.7, 0.2)]]:
        on_ground(i, c.x + q[0], c.y + q[1], atan2(-q[0], -q[1]))
        var kit: Kit = i._kit()
        for s in 12:
            var a := (s + 0.5) * TAU / 12.0
            var tint: Color = q[2] if s % 2 else WHITE
            var d := Vector3(cos(a), 0, sin(a))
            if s != 2 and s != 3:
                var local := Transform3D(Basis(Vector3.UP, -a), d * 4.4 + Vector3(0, 1.4, 0))
                kit.xf = i._at * local
                kit.box(Vector3.ZERO, Vector3(0.16, 2.9, 2.4), tint)
                i._solid(local, Vector3(0.25, 2.9, 2.4))
            kit.xf = i._at
            var part: Variant = kit._parts[Kit.MATTE]
            var e0 := Vector3(cos(a - 0.262) * 5.1, 2.7, sin(a - 0.262) * 5.1)
            var e1 := Vector3(cos(a + 0.262) * 5.1, 2.7, sin(a + 0.262) * 5.1)
            var top := Vector3(0, 6.4, 0)
            for up: float in [1.0, -1.0]:
                var normal := (d + Vector3(0, 0.9, 0)).normalized() * up
                kit.tri(part, kit.vert(part, e0, normal, tint), kit.vert(part, e1, normal, tint), kit.vert(part, top, normal, tint), normal)
        i._cone(Vector3(0, 4.5, 0), 5.1, 3.7)
        kit.ball(Vector3(0, 6.6, 0), Vector3.ONE * 0.35, GOLD, 10, 8, Kit.GLOW)
        i._chest(Vector3(0, 0.05, -2.6))
        i._loot(Vector3(1.6, 0.05, 0.6))
    # Stands et ballons
    for k in 5:
        var a := k * 1.25 + 0.4
        var p := c + Vector2.from_angle(a) * 14.0
        on_ground(i, p.x, p.y, -a - PI / 2.0)
        var paint := Color.from_hsv(k * 0.19, 0.6, 0.95)
        i.block(Vector3(0, 0.55, 0), Vector3(2.6, 1.1, 1.0), paint, true, 0.05)
        i.block(Vector3(0, 2.7, -0.2), Vector3(3.0, 0.2, 2.0), WHITE, true, 0.04)
        for x: float in [-1.2, 1.2]:
            i.block(Vector3(x, 1.8, -0.9), Vector3(0.12, 1.8, 0.12), steel, false)
        for b in 4:
            i._kit().ball(Vector3(-1.2 + b * 0.8, 3.3 + (b % 2) * 0.35, -0.2), Vector3(0.3, 0.36, 0.3), Color.from_hsv(b * 0.23, 0.6, 1.0), 9, 7, Kit.GLOW)
        if k % 2:
            i._loot(Vector3(0, 0, 1.6))
    i._pad(c.x, i.ground(c.x, c.y) + 0.15, c.y)


# ---------- Port des Nuages ----------

static func harbor(i: Node3D) -> void:
    var c: Vector2 = i.HARBOR
    var out := c.normalized()
    var turn := -out.angle()
    var wood := Color(0.6, 0.42, 0.27)
    var steel := Color(0.24, 0.3, 0.44)
    # Repère local : +x vers le vide
    var base := Transform3D(Basis(Vector3.UP, turn), Vector3(c.x, 0.0, c.y))
    i._at = base
    i.block(Vector3(6.0, -0.45, 0), Vector3(44.0, 1.4, 34.0), Color(0.62, 0.65, 0.72), true, 0.08)
    for k in 7:
        i.block(Vector3(-13.0 + k * 6.3, 0.27, 0), Vector3(0.25, 0.04, 33.0), GOLD, false)
    # Trois pontons au-dessus du vide
    for z: float in [-12.0, 0.0, 12.0]:
        for k in 7:
            i.block(Vector3(29.5 + k * 3.0, 0.1, z), Vector3(2.9, 0.3, 3.4), wood.lightened((k % 3) * 0.05), true, 0.03)
        for k in 4:
            for s: float in [-1.6, 1.6]:
                i.block(Vector3(30.0 + k * 6.0, 0.7, z + s), Vector3(0.22, 1.2, 0.22), wood.darkened(0.3), true)
    # Deux dirigeables amarrés
    for q: Array in [[37.0, -6.0, Color(0.9, 0.35, 0.3)], [40.0, 6.2, Color(0.25, 0.6, 0.95)]]:
        i._at = base * Transform3D(Basis.IDENTITY, Vector3(q[0], 0.35, q[1]))
        _airship(i, q[2])
        # Passerelle vers le ponton voisin
        var way := signf(q[1])
        i.block(Vector3(0, -0.12, way * 3.4), Vector3(1.8, 0.16, 3.2), wood.lightened(0.2), true, 0.02)
    # Entrepôt ouvert
    i._at = base * Transform3D(Basis.IDENTITY, Vector3(-4.0, 0.25, -8.5))
    i._wall(Vector3(-7.0, 0, -5.0), 14.0, 5.0, false, [[2.0, 2.0, 1.2, 3.0], [10.0, 2.0, 1.2, 3.0]], Color(0.75, 0.42, 0.3), steel)
    i._wall(Vector3(-7.0, 0, 5.0), 14.0, 5.0, false, [[4.5, 5.0, 0.0, 4.0]], Color(0.75, 0.42, 0.3), steel)
    for s: float in [-7.0, 7.0]:
        i._wall(Vector3(s, 0, -5.0), 10.0, 5.0, true, [[3.5, 3.0, 0.0, 3.0]], Color(0.75, 0.42, 0.3), steel)
    i.block(Vector3(0, 5.15, 0), Vector3(15.0, 0.3, 11.0), steel, true, 0.05)
    i.block(Vector3(-3.5, 2.5, -3.4), Vector3(6.5, 0.2, 2.8), wood, true)
    for k in 5:
        i.block(Vector3(0.4 + k * 0.7, 2.2 - k * 0.45, -3.4), Vector3(0.75, 0.3, 2.4), wood.lightened(0.1), true)
    i._chest(Vector3(-5.5, 2.6, -3.6), PI / 2.0)
    i._chest(Vector3(5.6, 0, -3.6), PI)
    i._loot(Vector3(0, 0, 0.5))
    i._loot(Vector3(-4.5, 0, 2.5))
    # Grue et conteneurs
    i._at = base * Transform3D(Basis.IDENTITY, Vector3(12.0, 0.25, 9.0))
    i.block(Vector3(0, 7.0, 0), Vector3(1.3, 14.0, 1.3), GOLD.darkened(0.1), true, 0.08)
    i.block(Vector3(6.0, 14.2, 0), Vector3(17.0, 0.9, 1.1), GOLD, true, 0.08)
    i.block(Vector3(-3.0, 13.2, 0), Vector3(2.0, 1.6, 1.8), Color(0.35, 0.38, 0.46), true, 0.1)
    i._kit().tube([Vector3(11.0, 13.8, 0), Vector3(11.0, 5.0, 0)], [0.05, 0.05], steel, 5, Kit.METAL)
    i.block(Vector3(11.0, 4.4, 0), Vector3(2.4, 1.2, 2.4), Color(0.85, 0.35, 0.2), true, 0.06)
    i._lift(Vector3(4.0, 0, 2.4), 15.8)
    i._loot(Vector3(2.0, 14.7, 0))
    var stack := [[-12.0, 8.0, 0.0, 0], [-9.2, 8.0, 0.0, 1], [-10.6, 8.2, 2.6, 2], [2.0, 12.0, 0.1, 2], [16.0, -10.0, 1.57, 0], [16.0, -13.0, 1.57, 1]]
    for q: Array in stack:
        var p: Vector3 = base * Vector3(q[0], 0, q[1])
        i._container(p.x, 0.25 - i.ground(p.x, p.z) + (2.6 if q[2] == 2.6 else 0.0), p.z, turn + (q[2] if q[2] < 2.0 else 0.0), q[3])
    i._at = base
    i._loot(Vector3(18.0, 0.25, 3.0))
    i._loot(Vector3(41.0, 0.25, -12.0))
    i._chest(Vector3(47.0, 0.25, 12.0), -PI / 2.0)
    for k in 5:
        var p: Vector3 = base * Vector3(-14.0 + k * 9.0, 0, 15.5)
        i.prop("lampadaire", p.x, 0.25, p.z, turn + PI / 2.0)
    var pad: Vector3 = base * Vector3(22.0, 0.25, -3.0)
    i._pad(pad.x, 0.35, pad.z)


# Dirigeable de 18 m, pont praticable entre deux pontons.
static func _airship(i: Node3D, tint: Color) -> void:
    var kit: Kit = i._kit()
    var wood := Color(0.52, 0.34, 0.22)
    kit.loft([[Vector3(-9.0, -0.6, 0), 0.3, 0.2, wood], [Vector3(-7.5, -1.0, 0), 1.1, 1.3, wood], [Vector3(-3.0, -1.4, 0), 1.6, 2.2, wood.lightened(0.05)], [Vector3(3.0, -1.4, 0), 1.6, 2.2, wood.lightened(0.05)], [Vector3(7.5, -1.0, 0), 1.2, 1.6, wood], [Vector3(9.0, -0.5, 0), 0.4, 0.3, wood]], 16, Vector3.UP, Vector3.BACK)
    i.block(Vector3(0, -0.15, 0), Vector3(15.0, 0.3, 4.2), wood.lightened(0.15), true, 0.03)
    for z: float in [-2.1, 2.1]:
        for x: float in [-5.0, 5.0]:
            i.block(Vector3(x, 0.45, z), Vector3(5.0, 0.7, 0.14), wood, true, 0.02)
    kit = i._kit()
    # Ballon
    var rings := []
    for k in 11:
        var t := k / 10.0
        var r := sqrt(maxf(0.0, 1.0 - pow(t * 2.0 - 1.0, 2.0))) * 3.4 + 0.02
        rings.append([Vector3(-10.0 + t * 20.0, 8.0, 0), r, r, tint if k % 2 else WHITE])
    kit.loft(rings, 18, Vector3.UP, Vector3.BACK)
    i._solid(Transform3D(Basis.IDENTITY, Vector3(0, 8.0, 0)), Vector3(14.0, 5.6, 4.8))
    for x: float in [-5.0, 0.0, 5.0]:
        for z: float in [-2.0, 2.0]:
            kit.tube([Vector3(x, 0.6, z), Vector3(x, 5.6, z * 1.1)], [0.05, 0.05], Color(0.85, 0.8, 0.65), 5)
    for s: float in [-1.0, 1.0]:
        kit.box(Vector3(-9.6, 8.0 + s * 2.6, 0), Vector3(2.6, 2.4, 0.2), tint, 0.08)
        kit.box(Vector3(-9.6, 8.0, s * 2.6), Vector3(2.6, 0.2, 2.4), tint, 0.08)
    kit.box(Vector3(-6.5, 1.1, 0), Vector3(0.2, 2.2, 0.2), wood.darkened(0.2))
    kit.lathe(Vector3(-6.3, 1.9, 0), Vector3.RIGHT, [[0, 0.7], [0.1, 0.7], [0.1, 0.52], [0, 0.52]], GOLD, 16, Kit.METAL)
    i._chest(Vector3(5.6, 0, 0), -PI / 2.0)
    i._loot(Vector3(-3.0, 0, 0))


# ---------- Station Solaire ----------

static func station(i: Node3D) -> void:
    var c: Vector2 = i.STATION
    var hull := Color(0.92, 0.94, 0.97)
    var navy := Color(0.16, 0.22, 0.4)
    # Parabole géante
    on_ground(i, c.x, c.y - 6.0)
    i.block(Vector3(0, 0.4, 0), Vector3(7.0, 1.0, 7.0), Color(0.7, 0.73, 0.8), true, 0.1)
    var kit: Kit = i._kit()
    kit.lathe(Vector3(0, 0.8, 0), Vector3.UP, [[0, 2.0], [5.0, 1.2], [6.5, 1.6], [6.5, 0.0]], hull, 20)
    i._pillar(Vector3(0, 4.0, 0), 1.6, 7.0)
    var tilt := Basis(Vector3.RIGHT, 0.55)
    kit.xf = i._at * Transform3D(tilt, Vector3(0, 8.0, 0))
    kit.lathe(Vector3.ZERO, Vector3.UP, [[0, 0.8], [0.3, 3.0], [1.4, 6.0], [2.9, 8.2], [3.1, 8.2], [1.7, 6.0], [0.6, 3.0], [0.35, 0.0]], hull, 30)
    kit.lathe(Vector3(0, 2.92, 0), Vector3.UP, [[0, 8.4], [0.25, 8.4], [0.25, 8.15], [0, 8.15]], CYAN, 30, Kit.GLOW)
    for k in 3:
        var d := Vector3(cos(k * TAU / 3.0), 0, sin(k * TAU / 3.0))
        kit.tube([d * 5.5 + Vector3(0, 1.4, 0), Vector3(0, 6.2, 0)], [0.1, 0.08], navy, 6, Kit.METAL)
    kit.ball(Vector3(0, 6.3, 0), Vector3.ONE * 0.6, Color(1.0, 0.5, 0.4), 12, 8, Kit.GLOW)
    kit.xf = i._at
    i._solid(Transform3D(tilt, Vector3(0, 8.6, 0)), Vector3(14.0, 0.6, 10.5))
    i._solid(Transform3D(tilt, Vector3(0, 8.6, 0)), Vector3(10.5, 0.6, 14.0))
    i._lift(Vector3(0, 0.2, 9.4), 9.0)
    i._chest(Vector3(2.8, 0.9, 2.4), 0.7)
    # Labos blancs reliés
    i.house(c.x - 13.0, c.y + 6.0, 0.0, 9.6, 8.6, 2, hull, navy, navy, "plat")
    i.house(c.x + 13.0, c.y + 7.0, 0.0, 8.6, 8.0, 1, hull, navy, navy, "plat")
    i.house(c.x + 1.0, c.y + 14.0, PI, 9.0, 8.0, 1, hull, navy, navy, "plat")
    # Champ de panneaux : on peut se mettre à couvert dessous
    for r in 2:
        for k in 5:
            var x: float = c.x - 16.0 + k * 8.0
            var z: float = c.y - 18.0 - r * 6.0
            if Vector2(x, z).distance_to(c + Vector2(0, -6)) < 9.0:
                continue
            on_ground(i, x, z)
            i.block(Vector3(0, 0.9, 0), Vector3(0.3, 1.9, 0.3), navy)
            var local := Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 2.0, 0))
            kit = i._kit()
            kit.xf = i._at * local
            kit.box(Vector3.ZERO, Vector3(6.2, 0.16, 3.6), hull, 0.03)
            for a in 4:
                for b in 2:
                    kit.box(Vector3(-2.25 + a * 1.5, 0.09, -0.85 + b * 1.7), Vector3(1.38, 0.05, 1.55), Color(0.12, 0.3, 0.75).lightened(0.08 * ((a + b) % 2)), 0.0, Kit.METAL)
            kit.xf = i._at
            i._solid(local, Vector3(6.2, 0.2, 3.6))
            if (k + r) % 3 == 0:
                i._loot(Vector3(1.2, 0, 1.8))
    i._pad(c.x - 9.0, i.ground(c.x - 9.0, c.y - 4.0) + 0.15, c.y - 4.0)
    for k in 5:
        var p := c + Vector2.from_angle(k * 1.26 + 0.5) * 23.0
        i.prop("lampadaire", p.x, i.ground(p.x, p.y), p.y, k)


# ---------- Marais Lumineux ----------

static func swamp(i: Node3D) -> void:
    var c: Vector2 = i.SWAMP
    # Champignons géants : trampolines naturels, du plus bas au plus haut
    var list := [[-9.0, -6.0, 3.0, 2.8], [-3.0, -11.0, 6.0, 3.2], [6.0, -9.0, 9.5, 3.6], [11.0, 0.0, 5.0, 3.0], [9.0, 10.0, 7.5, 3.4], [-4.0, 11.0, 4.0, 3.0], [-13.0, 5.0, 7.0, 3.3]]
    for k in list.size():
        var q: Array = list[k]
        var h: float = q[2]
        var r: float = q[3]
        on_ground(i, c.x + q[0], c.y + q[1], k)
        var glow := Color(0.35, 0.95, 0.8).lerp(Color(0.8, 0.45, 1.0), fmod(k * 0.37, 1.0))
        var kit: Kit = i._kit()
        kit.tube([Vector3(0, -0.6, 0), Vector3(0.2, h * 0.5, 0), Vector3(0, h, 0)], [r * 0.3, r * 0.2, r * 0.24], Color(0.86, 0.9, 0.86), 12)
        kit.lathe(Vector3(0, h - 0.35, 0), Vector3.UP, [[0.15, 0.3], [0.0, r], [0.35, r * 1.02], [0.8, r * 0.8], [1.1, r * 0.4], [1.2, 0.0]], glow.darkened(0.25), 22)
        kit.lathe(Vector3(0, h - 0.36, 0), Vector3.UP, [[0.16, r * 0.25], [0.0, r * 0.95]], glow, 22, Kit.GLOW)
        for s in 6:
            var a := s * 1.05
            kit.ball(Vector3(cos(a) * r * 0.62, h + 0.55, sin(a) * r * 0.62), Vector3(0.32, 0.12, 0.32), glow.lightened(0.5), 8, 5, Kit.GLOW)
        i._pillar(Vector3(0, h / 2.0, 0), r * 0.24, h)
        i._pillar(Vector3(0, h + 0.3, 0), r * 0.85, 0.75)
        i.jump_pads.append(i._at * Vector3(0, h + 0.7, 0))
        if k == 2:
            i._at = i._at * Transform3D(Basis.IDENTITY, Vector3(r * 0.62, h + 0.68, 0))
            i._loot(Vector3.ZERO)
    # Cabanes, passerelles et mares
    i.house(c.x - 1.0, c.y + 1.0, 0.8, 8.4, 7.6, 2, Color(0.42, 0.34, 0.28), Color(0.3, 0.26, 0.45), Color(0.25, 0.18, 0.14))
    i.house(c.x + 19.0, c.y + 12.0, -2.2, 8.0, 7.2, 1, Color(0.46, 0.36, 0.28), Color(0.25, 0.4, 0.42), Color(0.25, 0.18, 0.14))
    i.house(c.x - 18.0, c.y - 12.0, 0.9, 8.0, 7.2, 1, Color(0.42, 0.34, 0.28), Color(0.3, 0.26, 0.45), Color(0.25, 0.18, 0.14))
    for k in 34:
        var p: Vector2 = i._in_disc(c, 26.0)
        if p.distance_to(c + Vector2(-1, 1)) > 8.0:
            i.prop(["champignon", "fougere", "buisson", "champignon"][k % 4], p.x, i.ground(p.x, p.y) - 0.05, p.y, k * 2.1, i._rng.randf_range(0.8, 1.7))
    for p: Vector2 in i._scatter(c, 27.0, 18, 5.0, 14.0):
        i.prop("rond", p.x, i.ground(p.x, p.y) - 0.1, p.y, p.x, i._rng.randf_range(0.9, 1.3))
    for k in 6:
        var p: Vector2 = i._calm(c, 23.0)
        on_ground(i, p.x, p.y, k)
        if k == 0:
            i._chest(Vector3.ZERO)
        else:
            i._loot(Vector3.ZERO)
    i._pad(c.x + 16.0, i.ground(c.x + 16.0, c.y - 12.0) + 0.15, c.y - 12.0)


# ---------- Volcan Ardent ----------

static func volcano(i: Node3D) -> void:
    var c: Vector2 = i.VOLCANO
    var stone := Color(0.3, 0.25, 0.3)
    # Lac de lave et passerelle au-dessus du cratère
    i.place(c.x, i.LAVA, c.y)
    var lake := MeshInstance3D.new()
    var disc := CylinderMesh.new()
    disc.top_radius = 9.4
    disc.bottom_radius = 9.4
    disc.height = 0.1
    disc.radial_segments = 28
    lake.mesh = disc
    lake.material_override = i._lava_material()
    lake.position = Vector3(c.x, i.LAVA, c.y)
    i.add_child(lake)
    i._pillar(Vector3(0, -0.5, 0), 9.0, 1.0)
    i.place(c.x, i.LAVA + 3.2, c.y, 0.6)
    i.block(Vector3.ZERO, Vector3(24.0, 0.4, 2.6), stone.lightened(0.15), true, 0.06)
    i._pillar(Vector3(0, 0.0, 0), 3.2, 0.5)
    i._kit().lathe(Vector3(0, -0.6, 0), Vector3.UP, [[0, 0.3], [0.35, 3.0], [0.86, 3.2], [0.86, 0.0]], stone.lightened(0.2), 14)
    i._chest(Vector3(0, 0.26, 0), 0.5)
    i._loot(Vector3(2.0, 0.26, 0.6))
    # Coulées de lave sur les flancs
    for a: float in [0.9, 2.9, 4.6]:
        var path := []
        var radii := []
        for s in 9:
            var p := c + Vector2.from_angle(a + sin(s * 0.9) * 0.08) * (10.0 + s * 2.3)
            path.append(Vector3(p.x, i.ground(p.x, p.y) + 0.05, p.y))
            radii.append(0.55 + s * 0.09)
        i.place(0, 0, 0)
        i._at.origin = Vector3(c.x, 0, c.y)
        var shifted := path.map(func(v: Vector3) -> Vector3: return v - i._at.origin)
        i._kit().tube(shifted, radii, Color(1.0, 0.4, 0.1), 6, Kit.GLOW, 0.25, Color(0.75, 0.16, 0.05))
    for p: Vector2 in i._scatter(c, 33.0, 34, 3.6, 12.0):
        # Pas de rocher posé sur le butin
        var ring := p - c
        if absf(ring.length() - 26.0) < 3.0 and absf(wrapf(ring.angle() + 0.63, 0.0, 1.26) - 0.63) < 0.14:
            continue
        i.prop("cristal" if int(p.x) % 5 == 0 else "roche_noire", p.x, i.ground(p.x, p.y) - 0.2, p.y, p.y, i._rng.randf_range(0.7, 1.9))
    i.house(c.x + 27.0, c.y + 17.0, -2.1, 8.6, 7.6, 2, Color(0.5, 0.42, 0.42), Color(0.55, 0.22, 0.18), Color(0.2, 0.16, 0.2), "plat")
    for q: Vector2 in [Vector2(22, -4), Vector2(-6, 24)]:
        i._pad(c.x + q.x, i.ground(c.x + q.x, c.y + q.y) + 0.2, c.y + q.y)
    for k in 5:
        # Sur la partie la moins raide de cette portion de l'anneau
        var p := Vector2.ZERO
        var gentle := INF
        for q in 35:
            var spot: Vector2 = c + Vector2.from_angle(k * 1.26 + (q % 7 - 3) * 0.045) * (25.0 + (q / 7) * 2.5)
            var drop := 0.0
            for way: Vector2 in [Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:
                drop = maxf(drop, absf(i.ground(spot.x + way.x, spot.y + way.y) - i.ground(spot.x, spot.y)))
            if drop < gentle:
                gentle = drop
                p = spot
        on_ground(i, p.x, p.y)
        i._loot(Vector3.ZERO)
