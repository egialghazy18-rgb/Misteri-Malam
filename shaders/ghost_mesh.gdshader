shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.0;
uniform float step_amount = 0.0;
uniform float phase = 0.0;
uniform float walk = 0.0;
uniform float glow = 0.0;

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
    // Ujung rambut melambai.
    float w = UV.y * UV.y * sway;
    VERTEX.x += sin(TIME * 2.3 + VERTEX.y * 5.0 + VERTEX.z * 9.0) * 0.05 * w;
    // Ujung gaun terdorong kaki yang sedang melangkah.
    float low = (1.0 - smoothstep(0.35, 0.95, VERTEX.y)) * step_amount * walk;
    VERTEX.z -= sin(phase) * sign(VERTEX.x) * low;
    wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
    vec3 base = texture(tex, UV).rgb * tint;
    vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
    float facing = abs(dot(normalize(wnormal), view));
    vec3 light = vec3(0.14, 0.19, 0.3) * (0.45 + 0.55 * facing);
    light += vec3(1.0, 0.86, 0.66) * flashlight(wpos) * (0.12 + 0.3 * facing);
    light += vec3(0.1, 0.2, 0.35) * pow(1.0 - facing, 3.0);
    vec3 c = base * mix(light, vec3(2.0), glow);
    ALBEDO = grade(mix(c, fogged(c, wpos, CAMERA_POSITION_WORLD), 0.7));
}
