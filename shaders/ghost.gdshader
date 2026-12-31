shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform int kind = 0;
uniform float half_width = 0.5;
uniform float moving = 0.0;

varying vec3 wpos;

void vertex() {
    vec3 center = MODEL_MATRIX[3].xyz;
    vec3 to_cam = CAMERA_POSITION_WORLD - center;
    to_cam.y = 0.0;
    vec3 front = normalize(to_cam);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), front));
    vec3 p = VERTEX;
    float h = UV.y;
    float speed = 1.0 + moving * 1.6;
    if (kind == 0) {
        p.x += sin(TIME * 1.7 * speed + h * 3.0) * 0.06 * h;
        p.x += sin(TIME * 6.0 + h * 22.0) * 0.025 * smoothstep(0.5, 1.0, h);
        p.x += step(0.92, sin(TIME * 1.3)) * sin(TIME * 45.0) * 0.035 * (1.0 - smoothstep(0.1, 0.3, h));
    } else if (kind == 1) {
        float side = smoothstep(0.25, 0.9, abs(p.x) / half_width);
        p.y += max(sin(TIME * 5.0 * speed + sign(p.x) * 1.57), 0.0) * 0.16 * side;
        p.x += sin(TIME * 3.5 + h * 9.0) * 0.05 * h;
        p.y += sin(TIME * 10.0 * speed) * 0.025 * (1.0 - side);
    } else {
        p.x += sin(TIME * 2.2 * speed) * 0.09 * (1.0 - h);
        p.x += sin(TIME * 7.0 + h * 15.0) * 0.008;
    }
    wpos = center + right * p.x + vec3(0.0, p.y, 0.0) + front * p.z;
    POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wpos, 1.0);
}

void fragment() {
    vec4 t = texture(tex, UV);
    vec3 c = t.rgb * (vec3(0.22, 0.27, 0.38) + flashlight(wpos) * 0.33);
    ALBEDO = grade(mix(c, fogged(c, wpos, CAMERA_POSITION_WORLD), 0.6));
    ALPHA = t.a;
    ALPHA_SCISSOR_THRESHOLD = 0.45;
}
