extends SceneTree
# Range toutes les formes et icônes de l'interface en partie dans une seule image :
# le téléphone les dessine alors d'un seul coup. À relancer si une icône change.
# godot --headless --path . -s outils/planche.gd

const Hud := preload("res://scripts/hud.gd")


func _initialize() -> void:
    var sheet := Image.create_empty(1024, 1024, false, Image.FORMAT_RGBA8)
    sheet.fill(Color(1, 1, 1, 0))
    for k in Hud.GLYPHS.size():
        var svg := FileAccess.get_file_as_string("res://assets/icones/%s.svg" % Hud.GLYPHS[k])
        var picture := Image.new()
        picture.load_svg_from_string(svg, 1.0)
        picture.load_svg_from_string(svg, 128.0 / picture.get_width())
        picture.convert(Image.FORMAT_RGBA8)
        var region := Hud.glyph_region(k)
        for x in 128:
            for y in 128:
                sheet.set_pixel(int(region.position.x) + x, int(region.position.y) + y, Color(1, 1, 1, picture.get_pixel(x, y).a))
    # Disque, puis anneaux du plus grand rayon au plus petit : le trait garde la même épaisseur à l'écran
    for k in 4:
        var region := Hud.round_region(k)
        var thick := 0.0 if k == 0 else 2.6 * Hud.ROUND / float(Hud.HOOPS[k - 1])
        for x in int(region.size.x):
            for y in int(region.size.y):
                var gap := Vector2(x + 0.5, y + 0.5).distance_to(region.size / 2.0)
                var alpha := clampf(Hud.ROUND - gap + 0.5, 0.0, 1.0)
                if k > 0:
                    alpha = clampf(thick / 2.0 - absf(gap - Hud.ROUND + thick / 2.0) + 0.5, 0.0, 1.0)
                sheet.set_pixel(int(region.position.x) + x, int(region.position.y) + y, Color(1, 1, 1, alpha))
    # Coins coupés et aplat, prolongés au-delà de leur case pour des bords francs
    for k in 3:
        var region: Rect2 = [Hud.CUT_FIRST, Hud.CUT_LAST, Hud.PLAIN][k]
        for x in range(-24, int(region.size.x) + 24):
            for y in range(-24, int(region.size.y) + 24):
                var side := x + y + 1.0 - region.size.x
                var alpha: float = [clampf(side * 0.7 + 0.5, 0.0, 1.0), clampf(-side * 0.7 + 0.5, 0.0, 1.0), 1.0][k]
                sheet.set_pixel(int(region.position.x) + x, int(region.position.y) + y, Color(1, 1, 1, alpha))
    for x in 128:
        for y in 128:
            var reach := absf(x + 0.5 - 64.0) + absf(y + 0.5 - 64.0)
            sheet.set_pixel(int(Hud.GEM.position.x) + x, int(Hud.GEM.position.y) + y, Color(1, 1, 1, clampf((60.0 - reach) * 0.7 + 0.5, 0.0, 1.0)))
    print("planche : ", sheet.save_png("res://assets/images/planche.png"))
    quit()
