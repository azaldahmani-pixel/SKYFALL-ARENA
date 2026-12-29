shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
// Matière commune à tous les modèles. COLOR.a : 1 mat, 0,5 métal, 0 lumineux.
void fragment() {
    float glow = step(COLOR.a, 0.25);
    float metal = step(COLOR.a, 0.75) - glow;
    ALBEDO = COLOR.rgb * mix(0.86, 1.0, metal) * (1.0 - glow);
    EMISSION = COLOR.rgb * 1.25 * glow;
    METALLIC = 0.55 * metal;
    ROUGHNESS = mix(0.8, 0.32, metal);
    SPECULAR = 0.5 * (1.0 - glow);
    RIM = 0.22 * (1.0 - glow) * (1.0 - metal);
    RIM_TINT = 0.6;
}
