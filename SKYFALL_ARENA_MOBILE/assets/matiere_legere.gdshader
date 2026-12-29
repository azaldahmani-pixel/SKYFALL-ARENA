shader_type spatial;
render_mode vertex_lighting, specular_disabled, shadows_disabled;
// Même matière en qualité fluide : lumière calculée par sommet, sans reflets.
void fragment() {
    float glow = step(COLOR.a, 0.25);
    ALBEDO = COLOR.rgb * 0.92 * (1.0 - glow);
    EMISSION = COLOR.rgb * 1.25 * glow;
}
