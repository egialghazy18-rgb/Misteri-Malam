shader_type spatial;
render_mode unshaded, cull_back;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float scale = 0.4;
uniform float glow = 0.0;
uniform float bump = 1.0;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
    wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
    vec3 n = normalize(wnormal);
    vec2 uv = abs(n.y) > 0.6 ? wpos.xz : (abs(n.x) > abs(n.z) ? vec2(wpos.z, -wpos.y) : vec2(wpos.x, -wpos.y));
    vec3 sample_color = texture(tex, uv * scale).rgb;
    vec3 base = sample_color * tint;
    base *= 0.75 + texture(tex, uv * scale * 0.13).g * 1.5;
    // Relief dari terang-gelap tekstur: celah dan serat menonjol kena senter.
    float relief = 0.0;
    vec3 bumped = n;
    if (bump > 0.5) {
        vec3 weights = vec3(0.3, 0.6, 0.1);
        float h = dot(sample_color, weights);
        float du = (dot(texture(tex, uv * scale + vec2(0.004, 0.0)).rgb, weights) - h) / (h + 0.06);
        float dv = (dot(texture(tex, uv * scale + vec2(0.0, 0.004)).rgb, weights) - h) / (h + 0.06);
        vec3 tangent = abs(n.y) > 0.6 ? vec3(1, 0, 0) : (abs(n.x) > abs(n.z) ? vec3(0, 0, 1) : vec3(1, 0, 0));
        vec3 bitangent = abs(n.y) > 0.6 ? vec3(0, 0, 1) : vec3(0, -1, 0);
        bumped = normalize(n - (tangent * du + bitangent * dv) * 0.9);
        relief = clamp(du + dv, -0.6, 0.6);
    }
    vec3 to_light = normalize(flash_pos + vec3(0.25, -0.4, 0.0) - wpos);
    float ndl = max(dot(bumped, to_light), 0.0) * 0.85 + 0.15;
    float beam = flashlight(wpos);
    vec3 light = COLOR.rgb * 2.0 * (1.0 - relief * 0.35) + vec3(1.0, 0.84, 0.62) * beam * ndl;
    vec3 c = base * mix(light, vec3(1.6), glow);
    // Kilap tipis supaya permukaan tidak terasa datar.
    vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
    c += vec3(1.0, 0.9, 0.75) * pow(max(dot(bumped, normalize(to_light + view)), 0.0), 28.0) * beam * sample_color.g * 0.35;
    ALBEDO = grade(fogged(c, wpos, CAMERA_POSITION_WORLD));
}
