shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform int kind = 0;
uniform float half_width = 0.5;
uniform float height = 2.0;
uniform float moving = 0.0;
uniform float squash = 1.0;
uniform float still = 0.0;

varying vec3 wpos;

vec2 turn(vec2 p, vec2 pivot, float a) {
    vec2 d = p - pivot;
    return pivot + vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a));
}

void vertex() {
    vec3 center = MODEL_MATRIX[3].xyz;
    vec3 to_cam = CAMERA_POSITION_WORLD - center;
    to_cam.y = 0.0;
    vec3 front = normalize(to_cam);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), front));
    vec3 p = VERTEX;
    float h = UV.y;
    float side = p.x / half_width;
    float time = TIME * (1.0 - still);
    float walk = sin(time * (4.0 + moving * 5.0));
    p.y *= squash * (1.0 + sin(time * 2.0) * 0.012);
    p.x *= 2.0 - squash;
    // Kepala miring-miring dan kadang menyentak.
    float head = 1.0 - smoothstep(0.18, 0.34, h);
    float twitch = step(0.9, sin(time * 1.7)) * sin(time * 38.0) * 0.12;
    p.xy = mix(p.xy, turn(p.xy, vec2(0.0, height * 0.73), sin(time * 0.9) * 0.16 + twitch), head);
    if (kind == 0) {
        float arm = smoothstep(0.38, 0.75, abs(side)) * smoothstep(0.25, 0.45, h) * (1.0 - smoothstep(0.62, 0.72, h));
        p.x += walk * sign(side) * 0.09 * arm;
        p.y += sin(time * 4.0 + sign(side) * 1.6) * 0.09 * arm;
        p.z += walk * sign(side) * 0.2 * arm;
        float hem = smoothstep(0.45, 1.0, h);
        p.x += sin(time * 3.0 + h * 9.0) * 0.1 * hem;
        p.y += max(walk * sign(side), 0.0) * 0.1 * smoothstep(0.82, 1.0, h) * moving;
    } else if (kind == 1) {
        float arm = smoothstep(0.35, 0.8, abs(side));
        float stride = sin(time * (5.0 + moving * 4.0) + step(0.0, side) * 3.14159);
        p.y += max(stride, 0.0) * 0.3 * arm;
        p.z += stride * 0.3 * arm;
        p.x += sin(time * 3.5 + h * 8.0) * 0.11 * h * (1.0 - arm);
        p.y += sin(time * 10.0) * 0.05 * (1.0 - arm);
    } else {
        p.x += sin(time * 2.6) * 0.16 * (1.0 - h);
        p.x += sin(time * 8.0 + h * 14.0) * 0.015;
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
