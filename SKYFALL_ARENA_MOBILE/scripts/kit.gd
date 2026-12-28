extends RefCounted
# Boîte à outils de modélisation : fabrique des maillages lisses par le code.
# Tout un modèle tient dans un seul maillage coloré, donc très peu de travail pour le téléphone.

const MATTE := 0
const GLOW := 1
const METAL := 2

static var _materials: Array[Material] = []

var xf := Transform3D.IDENTITY
var bind: Array = [0, 1.0]
var skinned := false
var shade := 0.0              # ombre douce peinte sous les volumes
var _parts: Array[Part] = [Part.new(), Part.new(), Part.new()]


class Part:
    var v := PackedVector3Array()
    var n := PackedVector3Array()
    var c := PackedColorArray()
    var b := PackedInt32Array()
    var w := PackedFloat32Array()
    var i := PackedInt32Array()


static func materials() -> Array[Material]:
    if _materials.is_empty():
        for kind in 3:
            var mat := StandardMaterial3D.new()
            mat.vertex_color_use_as_albedo = true
            mat.vertex_color_is_srgb = true
            if kind == GLOW:
                mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
                mat.albedo_color = Color(1.25, 1.25, 1.25)
            elif kind == METAL:
                mat.metallic = 0.55
                mat.roughness = 0.32
            else:
                mat.albedo_color = Color(0.86, 0.86, 0.86)
                mat.roughness = 0.8
                mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
                mat.rim_enabled = true
                mat.rim = 0.22
                mat.rim_tint = 0.6
            _materials.append(mat)
    return _materials


func part(mat: int) -> Part:
    return _parts[mat]


func smooth(p: Part, first: int) -> void:
    _smooth(p, first)


func vert(p: Part, pos: Vector3, normal: Vector3, color: Color, binding: Array = bind) -> int:
    p.v.append(xf * pos)
    p.n.append(xf.basis * normal)
    p.c.append(color)
    if skinned:
        var count := binding.size() / 2
        for k in 4:
            p.b.append(int(binding[k * 2]) if k < count else 0)
            p.w.append(float(binding[k * 2 + 1]) if k < count else 0.0)
    return p.v.size() - 1


# Triangle orienté vers l'extérieur (Godot affiche les faces horaires).
func tri(p: Part, a: int, b: int, c: int, out: Vector3) -> void:
    var normal := (p.v[b] - p.v[a]).cross(p.v[c] - p.v[a])
    if normal.dot(xf.basis * out) > 0.0:
        p.i.append_array([a, c, b])
    else:
        p.i.append_array([a, b, c])


func quad(p: Part, a: int, b: int, c: int, d: int, out: Vector3) -> void:
    tri(p, a, b, c, out)
    tri(p, a, c, d, out)


# Boîte aux bords arrondis (bevel = 0 pour une boîte nette).
func box(center: Vector3, size: Vector3, color: Color, bevel := 0.0, mat := MATTE) -> void:
    var p := _parts[mat]
    var h := size / 2.0
    bevel = minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
    var ids := []
    for corner in 8:
        var s := Vector3(1 if corner & 1 else -1, 1 if corner & 2 else -1, 1 if corner & 4 else -1)
        var row := []
        for axis in 3:
            var pos := s * (h - Vector3.ONE * bevel)
            pos[axis] = s[axis] * h[axis]
            var normal := Vector3.ZERO
            normal[axis] = s[axis]
            row.append(vert(p, center + pos, normal, color))
        ids.append(row)
    for axis in 3:
        var u := 1 << ((axis + 1) % 3)
        var w := 1 << ((axis + 2) % 3)
        for side in 2:
            var base := (1 << axis) * side
            var normal := Vector3.ZERO
            normal[axis] = 1.0 if side else -1.0
            quad(p, ids[base][axis], ids[base | u][axis], ids[base | u | w][axis], ids[base | w][axis], normal)
    if bevel <= 0.0:
        return
    for axis in 3:
        var i := (axis + 1) % 3
        var j := (axis + 2) % 3
        for side in 4:
            var c1 := (1 << i) * (side & 1) | (1 << j) * (side >> 1)
            var c2 := c1 | (1 << axis)
            var out := Vector3.ZERO
            out[i] = 1.0 if side & 1 else -1.0
            out[j] = 1.0 if side >> 1 else -1.0
            quad(p, ids[c1][i], ids[c2][i], ids[c2][j], ids[c1][j], out)
    for corner in 8:
        var out := Vector3(1 if corner & 1 else -1, 1 if corner & 2 else -1, 1 if corner & 4 else -1)
        tri(p, ids[corner][0], ids[corner][1], ids[corner][2], out)


# Enveloppe lisse passant par des anneaux : [centre, rayon x, rayon y, couleur, os, arrondi].
func loft(rings: Array, seg := 12, ax := Vector3.RIGHT, ay := Vector3.BACK, mat := MATTE, caps := true) -> void:
    var p := _parts[mat]
    var first := p.v.size()
    for ring: Array in rings:
        var power: float = 2.0 / (ring[5] if ring.size() > 5 else 2.0)
        var binding: Array = ring[4] if ring.size() > 4 and ring[4] != null else bind
        for s in seg:
            var a := TAU * s / seg
            var ca := cos(a)
            var sa := sin(a)
            var x := signf(ca) * pow(absf(ca), power) * float(ring[1])
            var y := signf(sa) * pow(absf(sa), power) * float(ring[2])
            vert(p, ring[0] + ax * x + ay * y, Vector3.ZERO, ring[3], binding)
    for r in rings.size() - 1:
        var c0: Vector3 = rings[r][0]
        var c1: Vector3 = rings[r + 1][0]
        for s in seg:
            var t := (s + 1) % seg
            var a := first + r * seg + s
            var b := first + r * seg + t
            var c := a + seg
            var d := b + seg
            var angle := TAU * (s + 0.5) / seg
            var out := ax * cos(angle) + ay * sin(angle)
            # Deux anneaux au même endroit forment un disque : on suit la différence de rayon
            if c0.distance_to(c1) < 0.0005:
                out = ax.cross(ay) * (1.0 if r > 0 and (c0 - rings[r - 1][0]).dot(ax.cross(ay)) > 0.0 else -1.0)
            quad(p, a, b, d, c, out)
    if caps:
        for side in 2:
            var r := 0 if side == 0 else rings.size() - 1
            var near: int = 1 if side == 0 else rings.size() - 2
            var out: Vector3 = (rings[r][0] - rings[near][0]).normalized()
            var binding: Array = rings[r][4] if rings[r].size() > 4 and rings[r][4] != null else bind
            var mid := vert(p, rings[r][0], Vector3.ZERO, rings[r][3], binding)
            for s in seg:
                tri(p, mid, first + r * seg + s, first + r * seg + (s + 1) % seg, out)
    _smooth(p, first)


func _smooth(p: Part, first: int) -> void:
    var sums := PackedVector3Array()
    sums.resize(p.v.size() - first)
    var k := p.i.size() - 3
    while k >= 0 and p.i[k] >= first:
        var a := p.i[k]
        var b := p.i[k + 1]
        var c := p.i[k + 2]
        var normal := (p.v[c] - p.v[a]).cross(p.v[b] - p.v[a])
        sums[a - first] += normal
        sums[b - first] += normal
        sums[c - first] += normal
        k -= 3
    for j in sums.size():
        p.n[first + j] = sums[j].normalized() if sums[j].length_squared() > 0.0 else Vector3.UP


func ball(center: Vector3, radii: Vector3, color: Color, seg := 12, rows := 8, mat := MATTE) -> void:
    var p := _parts[mat]
    var first := p.v.size()
    for r in rows + 1:
        var lat := PI * r / rows
        for s in seg:
            var a := TAU * s / seg
            var unit := Vector3(sin(lat) * cos(a), cos(lat), sin(lat) * sin(a))
            vert(p, center + unit * radii, (unit / radii).normalized(), color)
    for r in rows:
        for s in seg:
            var t := (s + 1) % seg
            var a := first + r * seg + s
            var b := first + r * seg + t
            var out := (p.v[a] + p.v[b + seg]) * 0.5 - xf * center
            out = xf.basis.inverse() * out
            if r > 0:
                tri(p, a, b, b + seg, out)
            if r < rows - 1:
                tri(p, a, b + seg, a + seg, out)


# Tube qui suit un chemin : mèches, câbles, troncs, branches.
func tube(path: Array, radii: Array, color: Color, seg := 8, mat := MATTE, flatten := 1.0, tip: Variant = null) -> void:
    var rings := []
    var p := _parts[mat]
    var first := p.v.size()
    var side := Vector3.ZERO
    for k in path.size():
        var dir: Vector3 = (path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]).normalized()
        if side == Vector3.ZERO:
            side = dir.cross(Vector3.BACK if absf(dir.z) < 0.9 else Vector3.UP).normalized()
        side = (side - dir * side.dot(dir)).normalized()
        var up := side.cross(dir)
        var tint := color if tip == null else color.lerp(tip, float(k) / (path.size() - 1))
        for s in seg:
            var a := TAU * s / seg
            vert(p, path[k] + side * cos(a) * float(radii[k]) + up * sin(a) * float(radii[k]) * flatten, Vector3.ZERO, tint)
        rings.append([side, up])
    for r in path.size() - 1:
        for s in seg:
            var a := TAU * (s + 0.5) / seg
            var t := (s + 1) % seg
            var out: Vector3 = rings[r][0] * cos(a) + rings[r][1] * sin(a)
            quad(p, first + r * seg + s, first + r * seg + t, first + (r + 1) * seg + t, first + (r + 1) * seg + s, out)
    for side_id in 2:
        var r := 0 if side_id == 0 else path.size() - 1
        var out: Vector3 = path[r] - path[1 if side_id == 0 else path.size() - 2]
        var mid := vert(p, path[r], Vector3.ZERO, color if side_id == 0 or tip == null else tip)
        for s in seg:
            tri(p, mid, first + r * seg + s, first + r * seg + (s + 1) % seg, out)
    _smooth(p, first)


# Pièce tournée autour d'un axe, aux arêtes nettes : canons, lunettes, bouteilles. Profil : [position, rayon].
func lathe(origin: Vector3, axis: Vector3, profile: Array, color: Color, seg := 14, mat := MATTE) -> void:
    var p := _parts[mat]
    var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
    var up := side.cross(axis)
    for k in profile.size() - 1:
        var z0: float = profile[k][0]
        var r0: float = profile[k][1]
        var z1: float = profile[k + 1][0]
        var r1: float = profile[k + 1][1]
        var tint: Color = profile[k][2] if profile[k].size() > 2 else color
        var slope := Vector2(z1 - z0, r1 - r0).normalized()
        var first := p.v.size()
        for s in seg:
            var a := TAU * s / seg
            var radial := side * cos(a) + up * sin(a)
            var normal := (radial * slope.x - axis * slope.y).normalized()
            vert(p, origin + axis * z0 + radial * r0, normal, tint)
            vert(p, origin + axis * z1 + radial * r1, normal, tint)
        for s in seg:
            var t := (s + 1) % seg
            var a := TAU * (s + 0.5) / seg
            var out := (side * cos(a) + up * sin(a)) * slope.x - axis * slope.y
            quad(p, first + s * 2, first + t * 2, first + t * 2 + 1, first + s * 2 + 1, out)


# Silhouette découpée dans le plan (z, y) puis épaissie selon x, avec un chanfrein.
func extrude(outline: Array, half: float, color: Color, bevel := 0.004, mat := MATTE, x := 0.0) -> void:
    var p := _parts[mat]
    var poly := PackedVector2Array()
    for q: Array in outline:
        poly.append(Vector2(q[0], q[1]))
    if Geometry2D.is_polygon_clockwise(poly):
        poly.reverse()
    var count := poly.size()
    var inner := PackedVector2Array()
    for k in count:
        var e0 := (poly[k] - poly[(k + count - 1) % count]).normalized()
        var e1 := (poly[(k + 1) % count] - poly[k]).normalized()
        var n0 := Vector2(-e0.y, e0.x)
        var n1 := Vector2(-e1.y, e1.x)
        var mid := (n0 + n1).normalized()
        inner.append(poly[k] + mid * bevel / maxf(0.35, mid.dot(n0)))
    var faces := Geometry2D.triangulate_polygon(inner)
    var caps := []
    for s: float in [-1.0, 1.0]:
        var first := p.v.size()
        for q in inner:
            vert(p, Vector3(x + s * half, q.y, q.x), Vector3(s, 0, 0), color)
        for k in range(0, faces.size(), 3):
            tri(p, first + faces[k], first + faces[k + 1], first + faces[k + 2], Vector3(s, 0, 0))
        caps.append(first)
    for k in count:
        var t := (k + 1) % count
        var edge := (poly[t] - poly[k]).normalized()
        var normal := Vector3(0, -edge.x, edge.y)
        var ring := []
        for s: float in [-1.0, 1.0]:
            for q: Vector2 in [poly[k], poly[t]]:
                ring.append(vert(p, Vector3(x + s * (half - bevel), q.y, q.x), normal, color))
        quad(p, ring[0], ring[1], ring[3], ring[2], normal)
        quad(p, ring[0], ring[1], caps[0] + t, caps[0] + k, normal - Vector3.RIGHT)
        quad(p, ring[2], ring[3], caps[1] + t, caps[1] + k, normal + Vector3.RIGHT)


# lod : ajoute des versions simplifiées, choisies par le moteur selon la distance.
func commit(lod := false) -> ArrayMesh:
    if shade > 0.0:
        for kind: int in [MATTE, METAL]:
            var p := _parts[kind]
            for k in p.v.size():
                var dim := 1.0 - shade * (0.5 - 0.5 * p.n[k].y)
                p.c[k] = Color(p.c[k].r * dim, p.c[k].g * dim, p.c[k].b * lerpf(dim, 1.0, 0.15))
    if lod:
        return _commit_lod()
    var mesh := ArrayMesh.new()
    for kind in 3:
        var p := _parts[kind]
        if p.i.is_empty():
            continue
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(p))
        mesh.surface_set_material(mesh.get_surface_count() - 1, materials()[kind])
    return mesh


func _commit_lod() -> ArrayMesh:
    var source := ImporterMesh.new()
    for kind in 3:
        if not _parts[kind].i.is_empty():
            source.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays(_parts[kind]), [], {}, materials()[kind])
    if source.get_surface_count() == 0:
        return ArrayMesh.new()
    source.generate_lods(60.0, 60.0, [])
    return source.get_mesh()


func _arrays(p: Part) -> Array:
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = p.v
    arrays[Mesh.ARRAY_NORMAL] = p.n
    arrays[Mesh.ARRAY_COLOR] = p.c
    arrays[Mesh.ARRAY_INDEX] = p.i
    if skinned:
        arrays[Mesh.ARRAY_BONES] = p.b
        arrays[Mesh.ARRAY_WEIGHTS] = p.w
    return arrays
