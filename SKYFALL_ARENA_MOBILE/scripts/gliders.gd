extends Node3D
# Planeurs : chaque modèle a sa propre animation de dépliage, panneau par panneau.

const Kit := preload("res://scripts/kit.gd")

const LIST := {
    "delta": {"name": "Aile Nova", "rarity": 0, "price": 0, "text": "Lames d'acier qui s'ouvrent en éventail."},
    "toile": {"name": "Voile Horizon", "rarity": 1, "price": 300, "text": "Une grande voile qui se gonfle d'un coup."},
    "phenix": {"name": "Phénix", "rarity": 2, "price": 800, "text": "Ses plumes de feu se déploient une à une."},
    "prisme": {"name": "Ailes Prisme", "rarity": 3, "price": 1400, "text": "Des cristaux d'énergie qui naissent dans ton dos."},
}

static var _cache := {}

var open := 0.0
var target := 0.0
var id := ""
var _panels: Array[Dictionary] = []
var _time := 0.0


func build(glider_id: String) -> void:
    id = glider_id
    for child in get_children():
        child.queue_free()
    _panels.clear()
    call("_" + id)
    update(0.0)


func deploy() -> void:
    target = 1.0


func fold() -> void:
    target = 0.0


func update(delta: float) -> void:
    _time += delta
    open = move_toward(open, target, delta / 0.85)
    visible = open > 0.0
    if not visible:
        return
    for panel in _panels:
        var t := clampf((open - panel["delay"]) / 0.5, 0.0, 1.0)
        # Ressort : dépasse un peu puis se cale
        var e := 1.0 + 2.2 * pow(t - 1.0, 3.0) + 1.2 * pow(t - 1.0, 2.0)
        var node: Node3D = panel["node"]
        var from: Vector3 = panel["from"]
        var to: Vector3 = panel["to"]
        var flap: float = sin(_time * 2.4 + panel["delay"] * 5.0) * panel["flap"] * t
        node.rotation = from.lerp(to, e) + Vector3(0, 0, flap)
        node.scale = (panel["small"] as Vector3).lerp(Vector3.ONE, clampf(e, 0.02, 1.2))


func _mesh(key: String, maker: Callable) -> ArrayMesh:
    if not _cache.has(id + key):
        var kit := Kit.new()
        maker.call(kit)
        _cache[id + key] = kit.commit()
    return _cache[id + key]


func _panel(parent: Node3D, pos: Vector3, key: String, maker: Callable, from: Vector3, to: Vector3, delay: float, small := Vector3.ONE, flap := 0.0) -> Node3D:
    var pivot := Node3D.new()
    pivot.position = pos
    parent.add_child(pivot)
    var node := MeshInstance3D.new()
    node.mesh = _mesh(key, maker)
    pivot.add_child(node)
    _panels.append({"node": pivot, "from": from, "to": to, "delay": delay, "small": small, "flap": flap})
    return pivot


# Lame profilée partant vers x (côté = -1 ou 1).
static func _blade(kit: Kit, side: float, length: float, root: float, tip: float, sweep: float, color: Color, end: Color, thick := 0.03, mat := Kit.MATTE, arch := 0.0) -> void:
    var rings := []
    for k in 7:
        var t := k / 6.0
        var chord := lerpf(root, tip, t) * (1.0 if k < 6 else 0.25)
        rings.append([Vector3(side * length * t, sin(t * PI * 0.5) * arch, sweep * t * t), thick * (1.0 - t * 0.7), chord, color.lerp(end, t), null, 1.6])
    kit.loft(rings, 10, Vector3.UP, Vector3.BACK, mat)


func _handle(color: Color, glow: Color) -> void:
    var node := MeshInstance3D.new()
    node.mesh = _mesh("poignee", func(kit: Kit) -> void:
        for s: float in [-1.0, 1.0]:
            kit.tube([Vector3(s * 0.2, 0.0, 0.05), Vector3(s * 0.2, 0.0, -0.05)], [0.018, 0.018], Color(0.1, 0.11, 0.15), 8)
            kit.tube([Vector3(s * 0.2, 0.0, 0), Vector3(s * 0.17, 0.2, 0.0), Vector3(s * 0.05, 0.38, 0.0)], [0.014, 0.014, 0.016], color, 8, Kit.METAL)
        kit.loft([[Vector3(0, 0.4, -0.62), 0.01, 0.01, glow], [Vector3(0, 0.4, -0.5), 0.05, 0.04, color], [Vector3(0, 0.42, -0.1), 0.1, 0.08, color], [Vector3(0, 0.42, 0.3), 0.075, 0.07, color], [Vector3(0, 0.42, 0.5), 0.04, 0.05, color.darkened(0.3)]], 14, Vector3.RIGHT, Vector3.UP, Kit.METAL)
        kit.box(Vector3(0, 0.498, 0.05), Vector3(0.03, 0.02, 0.4), glow, 0.0, Kit.GLOW)
        kit.ball(Vector3(0, 0.42, 0.5), Vector3(0.045, 0.045, 0.02), glow, 12, 8, Kit.GLOW))
    add_child(node)


func _delta() -> void:
    var white := Color(0.93, 0.96, 1.0)
    var blue := Color(0.1, 0.42, 0.95)
    var glow := Color(0.25, 0.95, 1.0)
    _handle(white, glow)
    for side: float in [-1.0, 1.0]:
        for k in 5:
            var length := 1.95 - k * 0.24
            _panel(self, Vector3(side * 0.07, 0.43 - k * 0.012, -0.08 + k * 0.06), "l%d%d" % [side, k], func(kit: Kit) -> void:
                _blade(kit, side, length, 0.17, 0.07, 0.25, white if k % 2 == 0 else blue, blue if k % 2 == 0 else white, 0.022)
                kit.tube([Vector3(side * 0.1, 0.012, -0.15), Vector3(side * length * 0.55, 0.012, -0.05), Vector3(side * length * 0.96, 0.006, 0.17)], [0.008, 0.009, 0.004], glow, 6, Kit.GLOW),
                Vector3(0, -side * 1.45, side * 0.1), Vector3(0, -side * (0.02 + k * 0.2), side * 0.13), k * 0.11, Vector3(0.45, 1, 0.6), 0.02 * side)


func _toile() -> void:
    var colors := [Color(1.0, 0.45, 0.25), Color(1.0, 0.95, 0.86), Color(0.1, 0.65, 0.75)]
    for s: float in [-1.0, 1.0]:
        var bar := MeshInstance3D.new()
        bar.mesh = _mesh("barre", func(kit: Kit) -> void: kit.tube([Vector3(0, 0.0, 0.06), Vector3(0, 0.0, -0.06)], [0.02, 0.02], Color(0.15, 0.12, 0.12), 8))
        bar.position.x = s * 0.2
        add_child(bar)
    # Caissons de voile en arc, qui s'ouvrent du centre vers les bords
    for k in 9:
        var i := k - 4
        var a := i * 0.2
        var pos := Vector3(sin(a) * 1.75, cos(a) * 1.75 - 0.1, 0)
        var tint: Color = colors[absi(i) % 3]
        _panel(self, pos, "c%d" % i, func(kit: Kit) -> void:
            var half := 0.19
            var depth := 0.55 - absf(i) * 0.05
            var rings := []
            for r in 5:
                var t := (r - 2) / 2.0
                rings.append([Vector3(t * half, 0.03 - t * t * 0.035, 0), 0.06 - t * t * 0.022, depth, tint if absf(t) < 0.9 else tint.darkened(0.2), null, 2.4])
            kit.loft(rings, 14, Vector3.UP, Vector3.BACK)
            kit.box(Vector3(0, 0.0, -depth), Vector3(half * 1.7, 0.035, 0.03), Color(1, 0.9, 0.5), 0.01, Kit.GLOW),
            Vector3(0.9, 0, -a * 0.2), Vector3(0, 0, -a), absf(i) * 0.09, Vector3(0.1, 0.1, 0.15), 0.012)
        if absi(i) % 2 == 0:
            var hand := Vector3(signf(i + 0.1) * 0.2, 0, 0)
            _panel(self, hand, "f%d" % i, func(kit: Kit) -> void:
                for z: float in [-0.35, 0.35]:
                    kit.tube([Vector3.ZERO, pos - hand + Vector3(0, -0.03, z)], [0.004, 0.004], Color(0.95, 0.95, 0.95), 4),
                Vector3.ZERO, Vector3.ZERO, absf(i) * 0.09, Vector3(0.05, 0.4, 0.4))


func _phenix() -> void:
    var red := Color(0.95, 0.16, 0.08)
    var gold := Color(1.0, 0.75, 0.15)
    _handle(Color(0.85, 0.2, 0.08), gold)
    var head := MeshInstance3D.new()
    head.mesh = _mesh("tete", func(kit: Kit) -> void:
        kit.loft([[Vector3(0, 0.44, -0.42), 0.06, 0.06, red], [Vector3(0, 0.56, -0.6), 0.05, 0.055, red], [Vector3(0, 0.62, -0.74), 0.055, 0.055, gold], [Vector3(0, 0.6, -0.84), 0.03, 0.03, gold], [Vector3(0, 0.56, -0.95), 0.004, 0.004, Color(0.3, 0.12, 0.05)]], 12, Vector3.RIGHT, Vector3.UP)
        for s: float in [-1.0, 1.0]:
            kit.ball(Vector3(s * 0.045, 0.635, -0.77), Vector3(0.013, 0.016, 0.018), Color(1, 1, 0.8), 8, 6, Kit.GLOW)
        for k in 4:
            kit.tube([Vector3(0, 0.66, -0.7), Vector3(0, 0.8 + k * 0.02, -0.62 + k * 0.05), Vector3(0, 0.88 - k * 0.03, -0.45 + k * 0.08)], [0.014, 0.016, 0.002], red, 6, Kit.MATTE, 0.6, gold))
    add_child(head)
    for side: float in [-1.0, 1.0]:
        for k in 9:
            var length := 1.95 - absf(k - 2) * 0.17
            _panel(self, Vector3(side * (0.08 + k * 0.012), 0.44, -0.2 + k * 0.05), "p%d%d" % [side, k], func(kit: Kit) -> void:
                _blade(kit, side, length, 0.1, 0.085, 0.3 + k * 0.05, red, gold, 0.02, Kit.MATTE, 0.18)
                _blade(kit, side, length * 0.5, 0.115, 0.05, 0.12, Color(0.6, 0.06, 0.08), red, 0.035, Kit.MATTE, 0.1)
                kit.tube([Vector3(side * length * 0.55, 0.16, 0.1), Vector3(side * length * 0.8, 0.185, 0.2 + k * 0.03), Vector3(side * length * 0.99, 0.185, 0.3 + k * 0.05)], [0.006, 0.013, 0.002], Color(1, 0.92, 0.45), 6, Kit.GLOW),
                Vector3(0, -side * 1.5, -side * 1.25), Vector3(0, side * 0.32 - side * k * 0.19, side * (0.28 - k * 0.03)), k * 0.06, Vector3(0.5, 0.5, 0.5), 0.09 * side)
    for k in 5:
        _panel(self, Vector3(0, 0.42, 0.42), "q%d" % k, func(kit: Kit) -> void:
            kit.tube([Vector3.ZERO, Vector3(0, 0.05, 0.4), Vector3(0, -0.02, 0.9), Vector3(0, 0.06, 1.25)], [0.03, 0.05, 0.045, 0.004], red, 8, Kit.MATTE, 0.3, gold),
            Vector3(0.9, 0, 0), Vector3(0, (k - 2) * 0.22, 0), 0.2 + k * 0.05, Vector3(0.3, 0.3, 0.2))


func _prisme() -> void:
    var tints := [Color(0.35, 0.95, 1.0), Color(0.6, 0.5, 1.0), Color(1.0, 0.45, 0.9)]
    _handle(Color(0.2, 0.18, 0.4), Color(0.7, 0.9, 1.0))
    for side: float in [-1.0, 1.0]:
        for k in 7:
            var up := k < 4
            var length: float = [1.75, 1.95, 1.7, 1.3, 1.3, 1.2, 0.9][k]
            var angle: float = [0.85, 0.52, 0.22, -0.02, -0.28, -0.52, -0.8][k]
            _panel(self, Vector3(side * 0.1, 0.45 if up else 0.4, 0.05), "x%d%d" % [side, k], func(kit: Kit) -> void:
                var a: Color = tints[k % 3]
                var b: Color = tints[(k + 1) % 3]
                # Cristal taillé : quatre arêtes, cœur lumineux
                kit.loft([[Vector3(side * 0.18, 0, 0), 0.004, 0.004, a], [Vector3(side * length * 0.5, 0, 0), 0.12, 0.035, a.lerp(b, 0.5)], [Vector3(side * length * 0.72, 0, 0), 0.13, 0.04, b], [Vector3(side * length, 0, 0), 0.003, 0.003, b.lightened(0.4)]], 4, Vector3.UP, Vector3.BACK, Kit.METAL)
                kit.tube([Vector3(side * 0.12, 0, -0.03), Vector3(side * length * 0.6, 0, -0.045), Vector3(side * length * 0.95, 0, -0.012)], [0.008, 0.013, 0.003], Color(0.9, 1, 1), 6, Kit.GLOW),
                Vector3(0, -side * 1.3, side * 1.5), Vector3(0, -side * 0.25, side * angle), k * 0.075, Vector3(0.02, 0.02, 0.02), 0.05 * side)
