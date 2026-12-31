shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;

varying vec3 wpos;

void vertex() {
    float w = UV2.x;
    VERTEX.x += sin(TIME * 1.4 + VERTEX.z * 0.7 + VERTEX.x * 0.5) * 0.07 * w;
    VERTEX.z += cos(TIME * 1.1 + VERTEX.x * 0.6) * 0.05 * w;
    wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec4 t = texture(tex, UV);
    vec3 light = COLOR.rgb * 2.0 + vec3(1.0, 0.94, 0.82) * flashlight(wpos) * 0.8;
    ALBEDO = grade(fogged(t.rgb * light, wpos, CAMERA_POSITION_WORLD));
    ALPHA = t.a;
    ALPHA_SCISSOR_THRESHOLD = 0.4;
}
