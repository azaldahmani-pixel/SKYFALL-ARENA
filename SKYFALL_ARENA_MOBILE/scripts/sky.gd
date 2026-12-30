extends RefCounted
# Ciel, soleil et nuages communs au lobby et aux parties.

const Kit := preload("res://scripts/kit.gd")


static func setup(parent: Node3D, high: bool) -> Dictionary:
    Kit.quality(high)
    var world := WorldEnvironment.new()
    var env := Environment.new()
    var sky := Sky.new()
    var mat := ProceduralSkyMaterial.new()
    mat.sky_top_color = Color(0.1, 0.32, 0.75)
    mat.sky_horizon_color = Color(0.55, 0.8, 0.98)
    mat.sky_curve = 0.18
    mat.ground_horizon_color = Color(0.55, 0.8, 0.98)
    mat.ground_bottom_color = Color(0.3, 0.55, 0.85)
    mat.ground_curve = 0.25
    mat.sun_angle_max = 8.0
    sky.sky_material = mat
    sky.radiance_size = Sky.RADIANCE_SIZE_64
    if high:
        env.background_mode = Environment.BG_SKY
        env.sky = sky
    else:
        env.background_mode = Environment.BG_COLOR
        env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.62, 0.74, 1.0)
    env.ambient_light_energy = 0.5
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_white = 1.7
    env.fog_enabled = true
    env.fog_light_color = Color(0.62, 0.82, 0.98)
    env.fog_density = 0.00045
    env.fog_sky_affect = 0.0
    if high:
        env.glow_enabled = true
        env.glow_intensity = 0.45
        env.glow_bloom = 0.04
        env.glow_hdr_threshold = 1.0
    env.adjustment_enabled = high
    env.adjustment_saturation = 1.18
    env.adjustment_contrast = 1.04
    world.environment = env
    parent.add_child(world)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-46, -38, 0)
    sun.light_color = Color(1.0, 0.93, 0.8)
    sun.light_energy = 1.05
    sun.shadow_enabled = high
    sun.directional_shadow_max_distance = 95.0
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.shadow_blur = 1.4
    sun.shadow_normal_bias = 2.5
    parent.add_child(sun)
    var parts := {"env": env, "ciel": mat, "soleil": sun}
    if not high:
        var ball := SphereMesh.new()
        ball.radius = 850.0
        ball.height = 1700.0
        ball.radial_segments = 24
        ball.rings = 12
        var paint := ShaderMaterial.new()
        paint.shader = load("res://assets/ciel_leger.gdshader")
        paint.set_shader_parameter("sun_way", sun.basis.z)
        # Dessiné en dernier : seuls les morceaux de ciel visibles coûtent
        paint.render_priority = 100
        var dome := MeshInstance3D.new()
        dome.mesh = ball
        dome.material_override = paint
        dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        parent.add_child(dome)
        parts["dome"] = dome
    return parts


static func clouds(parent: Node3D, near: float, far: float, low: float, high: float, count := 34, fine := true) -> void:
    # Qualité fluide : la même silhouette avec dix fois moins de triangles
    var sides := 12 if fine else 7
    var kit := Kit.new()
    for q: Array in [[0.0, 0.0, 0.0, 1.0], [1.05, -0.12, 0.2, 0.75], [-1.0, -0.15, 0.1, 0.8], [0.45, 0.32, -0.2, 0.7], [-0.45, 0.28, 0.1, 0.62], [1.75, -0.25, 0.0, 0.45], [-1.7, -0.28, 0.15, 0.48]]:
        kit.ball(Vector3(q[0], q[1], q[2]), Vector3(q[3], q[3] * 0.62, q[3] * 0.85), Color(1, 1, 1), sides, 8 if fine else 4)
    var shape := kit.commit()
    var rng := RandomNumberGenerator.new()
    rng.seed = 5
    # Par quartiers de ciel : ceux qui sont derrière la caméra ne coûtent rien
    var parts := {}
    for i in count:
        var a := i * 2.4
        var pos := Vector3(cos(a), 0, sin(a)) * rng.randf_range(near, far) + Vector3(0, rng.randf_range(low, high), 0)
        var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(9, 24)), pos)
        parts.get_or_add(floori(fposmod(a, TAU) / TAU * 6.0), []).append(xf)
    for part: int in parts:
        var multi := MultiMesh.new()
        multi.transform_format = MultiMesh.TRANSFORM_3D
        multi.mesh = shape
        multi.instance_count = parts[part].size()
        for i in parts[part].size():
            multi.set_instance_transform(i, parts[part][i])
        var node := MultiMeshInstance3D.new()
        node.multimesh = multi
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        parent.add_child(node)
