shader_type spatial;
render_mode unshaded, cull_back;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float scale = 0.4;
uniform float glow = 0.0;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
    wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
    vec3 n = normalize(wnormal);
    vec2 uv = abs(n.y) > 0.6 ? wpos.xz : (abs(n.x) > abs(n.z) ? vec2(wpos.z, -wpos.y) : vec2(wpos.x, -wpos.y));
    vec3 base = texture(tex, uv * scale).rgb * tint;
    base *= 0.75 + texture(tex, uv * scale * 0.13).g * 1.5;
    float ndl = max(dot(n, normalize(flash_pos - wpos)), 0.0) * 0.6 + 0.4;
    vec3 light = COLOR.rgb * 2.0 + vec3(1.0, 0.94, 0.82) * flashlight(wpos) * ndl;
    vec3 c = base * mix(light, vec3(1.6), glow);
    ALBEDO = grade(fogged(c, wpos, CAMERA_POSITION_WORLD));
}
