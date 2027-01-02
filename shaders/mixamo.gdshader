shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
    vec3 c = texture(tex, UV).rgb * tint.rgb;
    float weave = fract(sin(dot(floor(UV * 900.0), vec2(12.9898, 78.233))) * 43758.5453);
    c *= 0.93 + 0.14 * weave;
    float key = clamp(dot(NORMAL, normalize(vec3(0.45, 0.55, 0.7))), 0.0, 1.0);
    float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
    c *= mix(vec3(0.34, 0.38, 0.5), vec3(1.08, 0.94, 0.8), key);
    c += vec3(0.5, 0.24, 0.12) * rim * 0.55;
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
    ALBEDO = mix(vec3(l), c, 1.18);
}
