shader_type spatial;
render_mode vertex_lighting, specular_disabled, shadows_disabled;
// Sol de la qualité fluide : mêmes motifs, calcul allégé.
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cells : repeat_enable, filter_linear_mipmap;
varying vec3 spot;
varying vec4 zone;
varying vec3 up;
varying vec2 beat;
void vertex() {
    spot = VERTEX;
    zone = vec4(UV, UV2);
    up = abs(NORMAL);
    beat = vec2(1.5 + 0.5 * sin(TIME * 1.3 + VERTEX.x * 0.2), 0.35 + 0.2 * sin(TIME * 0.9 + VERTEX.z * 0.15));
    COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
    vec2 p = up.y > 0.5 ? spot.xz : (up.x > up.z ? spot.zy : spot.xy);
    float fine = texture(grain, p * 0.11).r;
    float wide = texture(grain, spot.xz * 0.017).r;
    vec3 tint = COLOR.rgb * mix(0.72, 1.12, fine) * mix(0.86, 1.12, wide);
    vec3 light = vec3(0.0);
    if (zone.x + zone.y + zone.w > 0.01) {
        float cell = texture(cells, p * 0.045 + (fine - 0.85) * 0.05).r;
        float seam = smoothstep(0.0, 0.1, abs(up.y - 0.5)) * (up.y > 0.5 ? 1.0 : smoothstep(0.02, 0.2, abs(up.x - up.z)));
        float crack = (1.0 - smoothstep(0.03, 0.15, cell)) * seam;
        float heat = zone.x * crack * smoothstep(0.86, 0.94, wide + fine * 0.05);
        tint *= 1.0 - zone.x * crack * 0.6;
        tint = mix(tint, mix(tint * vec3(0.6, 0.86, 1.1), vec3(0.9, 0.97, 1.0), crack), zone.y * 0.55);
        light = heat * vec3(1.0, 0.2, 0.03) * beat.x + zone.w * crack * vec3(0.42, 0.2, 0.9) * beat.y;
    }
    if (zone.z > 0.01) {
        tint *= 1.0 + zone.z * 0.13 * sin(dot(spot.xz, vec2(3.4, 1.3)) + wide * 26.0) * step(0.5, up.y);
    }
    ALBEDO = tint;
    EMISSION = light;
}
