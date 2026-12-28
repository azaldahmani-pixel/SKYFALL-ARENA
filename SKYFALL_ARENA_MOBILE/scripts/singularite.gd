extends Node3D
# Étoile noire : aspire les adversaires de celui qui l'a lancée, puis implose.

const Kit := preload("res://scripts/kit.gd")

const LIFE := 3.0
const REACH := 10.5
const DAMAGE := 24.0

var game: Node3D
var caster: Node3D
var age := 0.0

var _core := MeshInstance3D.new()
var _disc := MeshInstance3D.new()
var _shell := MeshInstance3D.new()

static var _meshes: Array = []


func setup(owner_game: Node3D, from: Node3D) -> void:
    game = owner_game
    caster = from
    if _meshes.is_empty():
        _make()
    for k in 3:
        var node: MeshInstance3D = [_core, _disc, _shell][k]
        node.mesh = _meshes[k]
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(node)


static func _make() -> void:
    var core := SphereMesh.new()
    core.radius = 0.62
    core.height = 1.24
    core.radial_segments = 24
    core.rings = 12
    var black := StandardMaterial3D.new()
    black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    black.albedo_color = Color(0.015, 0.0, 0.03)
    core.material = black
    var disc := PlaneMesh.new()
    disc.size = Vector2(5.2, 5.2)
    var swirl := Shader.new()
    swirl.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    float r = length(p);
    float a = atan(p.y, p.x);
    float arm = 0.5 + 0.5 * sin(a * 3.0 + 9.0 * log(r + 0.02) + TIME * 9.0);
    float ring = smoothstep(0.24, 0.3, r) * (1.0 - smoothstep(0.35, 1.0, r));
    ALBEDO = mix(vec3(0.45, 0.12, 0.95), vec3(1.0, 0.72, 0.9), clamp(arm * (1.3 - r), 0.0, 1.0)) * 1.2;
    ALPHA = ring * (0.35 + arm * 0.65);
}
"""
    var mat := ShaderMaterial.new()
    mat.shader = swirl
    disc.material = mat
    var shell := SphereMesh.new()
    shell.radius = 1.0
    shell.height = 2.0
    shell.radial_segments = 28
    shell.rings = 14
    var bend := Shader.new()
    bend.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
void fragment() {
    float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 4.0);
    ALBEDO = vec3(0.75, 0.4, 1.0);
    ALPHA = rim * 0.4;
}
"""
    var glass := ShaderMaterial.new()
    glass.shader = bend
    shell.material = glass
    _meshes = [core, disc, shell]


func _physics_process(delta: float) -> void:
    age += delta
    var grow := minf(1.0, age * 3.5) * (1.0 if age < LIFE - 0.25 else maxf(0.02, (LIFE - age) * 4.0))
    _core.scale = Vector3.ONE * grow * (1.0 + sin(age * 21.0) * 0.04)
    _disc.scale = Vector3.ONE * grow
    _disc.rotation = Vector3(0.32, age * 1.5, 0.14)
    _shell.scale = Vector3.ONE * lerpf(REACH * 0.62, 1.2, fposmod(age * 1.4, 1.0)) * grow
    for fighter in game.fighters:
        if not fighter.simulated or not fighter.alive or not caster.hostile(fighter) or fighter.state not in ["sol", "ailes", "grappin"]:
            continue
        var offset: Vector3 = global_position - fighter.chest()
        var gap := offset.length()
        if gap < REACH and gap > 0.7:
            fighter.wind += offset / gap * lerpf(15.0, 7.0, gap / REACH) * minf(1.0, age * 2.0)
    if age < LIFE:
        return
    game.show_wave(global_position - Vector3(0, 0.6, 0), 6.0, Color(0.85, 0.4, 1.0))
    game.show_burst(global_position, Color(1.0, 0.7, 0.95), 24, 9.0)
    game.sound_at("impact", global_position)
    for fighter in game.fighters.duplicate():
        if fighter.simulated and fighter.alive and caster.hostile(fighter):
            var gap: float = fighter.chest().distance_to(global_position)
            if gap < 5.5:
                fighter.take_damage(DAMAGE * caster.power, caster)
    queue_free()
