extends SceneTree
# Fabrique l'île une fois pour toutes et l'enregistre dans assets/ile.scn.
# godot --headless --path . -s outils/cuisson.gd

const Island := preload("res://scripts/island.gd")


func _initialize() -> void:
    var island := Island.new()
    island.build(false, true)
    var scene := Node3D.new()
    scene.name = "Ile"
    for key: String in Island.LISTS:
        scene.set_meta(key, Array(island.get(key)))
    scene.set_meta("sol", island.soil_mat)
    var count := 0
    for node: Node in island.get_children():
        island.remove_child(node)
        node.name = "n%d" % count
        count += 1
        scene.add_child(node)
        node.owner = scene
        for child: Node in node.find_children("*", "", true, false):
            child.owner = scene
    var packed := PackedScene.new()
    packed.pack(scene)
    var error := ResourceSaver.save(packed, Island.BAKED, ResourceSaver.FLAG_COMPRESS)
    print("île enregistrée : ", error, " ", count, " éléments, ", FileAccess.get_file_as_bytes(Island.BAKED).size() / 1024, " Ko")
    quit()
