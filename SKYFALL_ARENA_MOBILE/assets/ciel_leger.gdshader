shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Ciel de la qualité fluide : un simple dôme, sans recalcul de reflets.
uniform vec3 top : source_color = vec3(0.1, 0.32, 0.75);
uniform vec3 low : source_color = vec3(0.55, 0.8, 0.98);
uniform vec3 deep : source_color = vec3(0.3, 0.55, 0.85);
uniform vec3 sun_color : source_color = vec3(1.0);
uniform vec3 sun_way = vec3(0.0, 1.0, 0.0);
uniform sampler2D cover : source_color, repeat_enable, filter_linear;
uniform float stars = 0.0;
varying vec3 way;
void vertex() { way = VERTEX; }
void fragment() {
    vec3 d = normalize(way);
    float up = pow(1.0 - clamp(abs(d.y), 0.0, 1.0), d.y > 0.0 ? 5.0 : 4.0);
    vec3 color = mix(d.y > 0.0 ? top : deep, low, up);
    color += sun_color * smoothstep(0.9903, 0.9995, dot(d, sun_way));
    if (stars > 0.02) {
        vec4 dots = textureLod(cover, UV, 0.0);
        color += dots.rgb * dots.a * stars;
    }
    ALBEDO = color;
}
