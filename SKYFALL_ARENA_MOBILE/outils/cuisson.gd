extends SceneTree
# Fabrique l'île une fois pour toutes et l'enregistre dans assets :
#   ile.scn           terrain, bâtiments, collisions et listes, communs aux deux qualités
#   decor.scn         arbres, rochers, herbe… en belle qualité
#   decor_leger.scn   le même décor en qualité fluide : fondu en quelques grands morceaux par secteur,
#                     plus deux versions « horizon » de chaque quartier, qui remplacent tout le reste de loin
# godot --path . -s outils/cuisson.gd

const Island := preload("res://scripts/island.gd")
const Kit := preload("res://scripts/kit.gd")
const BIG := 45.0             # taille d'un secteur pour les arbres et rochers
const SMALL := 34.0           # et pour les petites choses, visibles seulement de près
const FINE := 0.04            # erreur admise, en proportion de la taille du modèle
const CRUMB := 2.2            # taille des morceaux oubliés à l'horizon
const CASE := 2.4             # taille des cases où les points sont regroupés, au plus loin
const GRASS := 0.3            # part de l'herbe gardée

var _models := {}
var _quarters := {}           # tout ce que contient chaque quartier


func _initialize() -> void:
    var island := Island.new()
    island.build(false, true)
    var scene := Node3D.new()
    for key: String in Island.LISTS:
        scene.set_meta(key, Array(island.get(key)))
    scene.set_meta("sol", island.soil_mat)
    var rich := Node3D.new()
    var sectors := {}
    for node: Node in island.get_children():
        island.remove_child(node)
        if node is MultiMeshInstance3D and node.multimesh.mesh is ArrayMesh:
            _gather(node, sectors)
            rich.add_child(node)
        else:
            if node is MeshInstance3D and node.mesh is ArrayMesh and not node.has_meta("tour"):
                var mat: Material = node.mesh.surface_get_material(0)
                var quarter := _quarter(node.transform * node.get_aabb().get_center())
                node.set_meta("quartier", quarter)
                _quarters[quarter]["sol" if mat == island.soil_mat else "bati"].append([node.mesh, node.transform])
            scene.add_child(node)
    _store(scene, Island.BAKED)
    _store(rich, Island.DECOR)
    var light := Node3D.new()
    var total := 0
    for key: String in sectors:
        var node := MeshInstance3D.new()
        node.mesh = _melt(sectors[key])
        node.position = sectors[key]["centre"]
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        if key.begins_with("petit"):
            node.visibility_range_end = 110.0
        else:
            var quarter := _quarter(node.position)
            node.set_meta("quartier", quarter)
            _quarters[quarter]["bati"].append([node.mesh, node.transform])
        total += node.mesh.surface_get_array_index_len(0) / 3
        light.add_child(node)
    print(sectors.size(), " secteurs légers, ", total, " triangles")
    for level in [1, 2]:
        var count := [0, 0]
        for quarter: Vector2i in _quarters:
            var node := MeshInstance3D.new()
            node.mesh = _horizon(quarter, island.soil_mat, count, level == 2)
            node.position = _middle(quarter)
            node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            node.set_meta("horizon", quarter)
            node.set_meta("niveau", level)
            light.add_child(node)
        print(_quarters.size(), " quartiers, horizon ", level, " : ", count[0], " triangles de sol, ", count[1], " de décor")
    _store(light, Island.DECOR_LIGHT)
    quit()


func _store(scene: Node3D, path: String) -> void:
    var count := 0
    for node: Node in scene.get_children():
        node.name = "n%d" % count
        count += 1
        node.owner = scene
        for child: Node in node.find_children("*", "", true, false):
            child.owner = scene
    var packed := PackedScene.new()
    packed.pack(scene)
    var error := ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS)
    print(path, " : ", error, " ", count, " éléments, ", FileAccess.get_file_as_bytes(path).size() / 1024, " Ko")


# Range chaque exemplaire du décor dans son secteur.
func _gather(node: MultiMeshInstance3D, sectors: Dictionary) -> void:
    var small := node.visibility_range_end > 0.0
    var size := SMALL if small else BIG
    var multi := node.multimesh
    var shown := multi.instance_count
    if node.has_meta("herbe"):
        shown = int(shown * GRASS)
    for k in shown:
        var xf := node.transform * multi.get_instance_transform(k)
        var cell := Vector2i(floori(xf.origin.x / size), floori(xf.origin.z / size))
        var key := "%s %d %d" % ["petit" if small else "grand", cell.x, cell.y]
        if not sectors.has(key):
            sectors[key] = {"centre": Vector3((cell.x + 0.5) * size, 0, (cell.y + 0.5) * size), "liste": []}
        sectors[key]["liste"].append([multi.mesh, xf])


func _quarter(at: Vector3) -> Vector2i:
    var key := Vector2i(floori(at.x / Island.QUARTER), floori(at.z / Island.QUARTER))
    if not _quarters.has(key):
        _quarters[key] = {"sol": [], "bati": []}
    return key


func _middle(quarter: Vector2i) -> Vector3:
    return Vector3((quarter.x + 0.5) * Island.QUARTER, 0, (quarter.y + 0.5) * Island.QUARTER)


# Tout un quartier en un maillage de deux matières, très simplifié.
func _horizon(quarter: Vector2i, soil: Material, count: Array, deep: bool) -> ArrayMesh:
    var out := ImporterMesh.new()
    for kind: String in ["sol", "bati"]:
        var list: Array = _quarters[quarter][kind]
        if list.is_empty():
            continue
        var v := PackedVector3Array()
        var n := PackedVector3Array()
        var c := PackedColorArray()
        var u := PackedVector2Array()
        var u2 := PackedVector2Array()
        var index := PackedInt32Array()
        for row: Array in list:
            var arrays: Array = row[0].surface_get_arrays(0)
            var xf: Transform3D = row[1]
            xf.origin -= _middle(quarter)
            var first := v.size()
            v.append_array(xf * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
            n.append_array(arrays[Mesh.ARRAY_NORMAL])
            c.append_array(arrays[Mesh.ARRAY_COLOR])
            if kind == "sol":
                u.append_array(arrays[Mesh.ARRAY_TEX_UV])
                u2.append_array(arrays[Mesh.ARRAY_TEX_UV2])
            var kept: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
            if kind == "bati":
                kept = _without_crumbs(arrays[Mesh.ARRAY_VERTEX], kept)
            for k in kept:
                index.append(first + k)
        var full := []
        full.resize(Mesh.ARRAY_MAX)
        full[Mesh.ARRAY_VERTEX] = v
        full[Mesh.ARRAY_NORMAL] = n
        full[Mesh.ARRAY_COLOR] = c
        full[Mesh.ARRAY_INDEX] = index
        if kind == "sol":
            full[Mesh.ARRAY_TEX_UV] = u
            full[Mesh.ARRAY_TEX_UV2] = u2
        var base := index
        if deep and kind == "bati":
            # Points regroupés par cases ; ce qui est trop fin pour y survivre est seulement simplifié
            var lost := PackedInt32Array()
            base = _cluster(full, index, lost)
            base.append_array(_reduced(full, lost, 5.0))
        else:
            base = _reduced(full, index, 3.0 if kind == "bati" else (2.6 if deep else 1.0))
        count[0 if kind == "sol" else 1] += base.size() / 3
        var used := {}
        var keep := PackedInt32Array()
        var light := PackedInt32Array()
        for k in base:
            if not used.has(k):
                used[k] = used.size()
                keep.append(k)
            light.append(used[k])
        var small := []
        small.resize(Mesh.ARRAY_MAX)
        for slot in Mesh.ARRAY_INDEX:
            if full[slot] == null:
                continue
            var all: Variant = full[slot]
            var part: Variant = all.duplicate()
            part.resize(keep.size())
            for k in keep.size():
                part[k] = all[keep[k]]
            small[slot] = part
        small[Mesh.ARRAY_INDEX] = light
        out.add_surface(Mesh.PRIMITIVE_TRIANGLES, small, [], {}, soil if kind == "sol" else Kit.material(), "", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
    out.generate_lods(60.0, 60.0, [])
    return out.get_mesh()


func _reduced(full: Array, index: PackedInt32Array, error: float) -> PackedInt32Array:
    if index.is_empty():
        return index
    var arrays := full.duplicate()
    arrays[Mesh.ARRAY_INDEX] = index
    var source := ImporterMesh.new()
    source.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
    source.generate_lods(60.0, 60.0, [])
    var base := index
    for k in source.get_surface_lod_count(0):
        if source.get_surface_lod_size(0, k) < error:
            base = source.get_surface_lod_indices(0, k)
    return base


func _cluster(full: Array, index: PackedInt32Array, lost: PackedInt32Array) -> PackedInt32Array:
    var v: PackedVector3Array = full[Mesh.ARRAY_VERTEX]
    var n: PackedVector3Array = full[Mesh.ARRAY_NORMAL]
    var c: PackedColorArray = full[Mesh.ARRAY_COLOR]
    var spots := {}
    var chosen := {}
    var cell := {}
    var slot := {}
    for k in index:
        if cell.has(k):
            continue
        var at := Vector3i((v[k] / CASE).floor())
        cell[k] = at
        var spot: Array = spots.get_or_add(at, [Vector3.ZERO, 0])
        spot[0] += v[k]
        spot[1] += 1
        # Même case, même côté et même couleur : un seul point
        var look := [at, Vector3i((n[k] * 1.4).round()), Vector3i(roundi(c[k].r * 7.0), roundi(c[k].g * 7.0), roundi(c[k].b * 7.0)), roundi(c[k].a * 2.0)]
        slot[k] = chosen.get_or_add(look, k)
    var groups := _groups(v, index)
    var alive := {}
    var seen := {}
    var out := PackedInt32Array()
    for k in range(0, index.size(), 3):
        var a: Vector3i = cell[index[k]]
        var b: Vector3i = cell[index[k + 1]]
        var d: Vector3i = cell[index[k + 2]]
        if a == b or b == d or a == d:
            continue
        alive[groups[k / 3]] = true
        var corners := [a, b, d]
        corners.sort()
        if seen.has(corners):
            continue
        seen[corners] = true
        out.append_array([slot[index[k]], slot[index[k + 1]], slot[index[k + 2]]])
    for k in range(0, index.size(), 3):
        if not alive.has(groups[k / 3]):
            lost.append_array([index[k], index[k + 1], index[k + 2]])
    # Chaque point retenu se place au milieu de sa case
    var middles := v.duplicate()
    for look: Array in chosen:
        var spot: Array = spots[look[0]]
        middles[chosen[look]] = spot[0] / spot[1]
    # Les points des morceaux trop fins restent à leur place
    var moved := {}
    for k in out.size():
        var from := out[k]
        if not moved.has(from):
            moved[from] = v.size()
            v.append(middles[from])
            n.append(n[from])
            c.append(c[from])
        out[k] = moved[from]
    full[Mesh.ARRAY_VERTEX] = v
    full[Mesh.ARRAY_NORMAL] = n
    full[Mesh.ARRAY_COLOR] = c
    return out


# Retire les morceaux trop petits pour être vus de loin.
func _without_crumbs(v: PackedVector3Array, index: PackedInt32Array) -> PackedInt32Array:
    var groups := _groups(v, index)
    var boxes := {}
    for k in index.size():
        var c := groups[k / 3]
        boxes[c] = (boxes[c] as AABB).expand(v[index[k]]) if boxes.has(c) else AABB(v[index[k]], Vector3.ZERO)
    var out := PackedInt32Array()
    for k in range(0, index.size(), 3):
        if (boxes[groups[k / 3]] as AABB).size.length() > CRUMB:
            out.append_array([index[k], index[k + 1], index[k + 2]])
    return out


# Numéro du morceau d'un seul tenant auquel appartient chaque triangle.
func _groups(v: PackedVector3Array, index: PackedInt32Array) -> PackedInt32Array:
    var spots := {}
    var chief := PackedInt32Array()
    var weld := {}
    for k in index:
        if weld.has(k):
            continue
        var spot := Vector3i(v[k] * 200.0)
        if not spots.has(spot):
            spots[spot] = chief.size()
            chief.append(chief.size())
        weld[k] = spots[spot]
    for k in range(0, index.size(), 3):
        var a := _chief(chief, weld[index[k]])
        chief[_chief(chief, weld[index[k + 1]])] = a
        chief[_chief(chief, weld[index[k + 2]])] = a
    var out := PackedInt32Array()
    for k in range(0, index.size(), 3):
        out.append(_chief(chief, weld[index[k]]))
    return out


func _chief(chief: PackedInt32Array, k: int) -> int:
    while chief[k] != k:
        chief[k] = chief[chief[k]]
        k = chief[k]
    return k


# Un seul maillage pour tout le secteur, avec ses versions allégées.
func _melt(sector: Dictionary) -> ArrayMesh:
    var v := PackedVector3Array()
    var n := PackedVector3Array()
    var c := PackedColorArray()
    var index := PackedInt32Array()
    var center: Vector3 = sector["centre"]
    for row: Array in sector["liste"]:
        var model := _simple(row[0])
        var xf: Transform3D = row[1]
        xf.origin -= center
        var turn := xf.basis.orthonormalized()
        var first := v.size()
        for p: Vector3 in model[0]:
            v.append(xf * p)
        for p: Vector3 in model[1]:
            n.append(turn * p)
        c.append_array(model[2])
        for k: int in model[3]:
            index.append(first + k)
    return _with_lods(v, n, c, index).get_mesh()


# Un modèle du décor, déjà simplifié : on ne perd que des détails invisibles en jouant.
func _simple(mesh: ArrayMesh) -> Array:
    if _models.has(mesh):
        return _models[mesh]
    var arrays := mesh.surface_get_arrays(0)
    var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
    var c: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
    var base: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    var source := _with_lods(v, n, c, base)
    for k in source.get_surface_lod_count(0):
        if source.get_surface_lod_size(0, k) < mesh.get_aabb().size.length() * FINE:
            base = source.get_surface_lod_indices(0, k)
    var used := {}
    var out := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
    for k in base:
        if not used.has(k):
            used[k] = used.size()
            out[0].append(v[k])
            out[1].append(n[k])
            out[2].append(c[k])
        out[3].append(used[k])
    _models[mesh] = out
    return out


func _with_lods(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, index: PackedInt32Array) -> ImporterMesh:
    var out := []
    out.resize(Mesh.ARRAY_MAX)
    out[Mesh.ARRAY_VERTEX] = v
    out[Mesh.ARRAY_NORMAL] = n
    out[Mesh.ARRAY_COLOR] = c
    out[Mesh.ARRAY_INDEX] = index
    var source := ImporterMesh.new()
    source.add_surface(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Kit.material(), "", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
    source.generate_lods(60.0, 60.0, [])
    return source
