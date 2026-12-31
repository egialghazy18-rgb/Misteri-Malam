shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"

uniform float sway = 0.0;
uniform float step_amount = 0.0;
uniform float phase = 0.0;
uniform float walk = 0.0;

varying vec3 wpos;
varying vec3 wnormal;
varying vec3 lpos;

void vertex() {
    lpos = VERTEX;
    // Rambut yang menggantung melambai pelan.
    float hang = max(-VERTEX.y - 0.18, 0.0) * sway;
    VERTEX.x += sin(TIME * 1.9 + VERTEX.y * 5.0 + VERTEX.z * 9.0) * 0.06 * hang;
    // Ujung gaun terdorong kaki yang sedang melangkah.
    float low = (1.0 - smoothstep(0.35, 0.95, VERTEX.y)) * step_amount * walk;
    // Peralihan kiri-kanan dibuat halus agar kain tidak robek; ujungnya tertinggal ke belakang.
    VERTEX.z -= sin(phase) * clamp(VERTEX.x * 6.0, -1.0, 1.0) * low * 0.8;
    VERTEX.z += low * 0.45 + sin(phase * 2.0 + VERTEX.x * 9.0) * low * 0.2;
    wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float grain(vec3 p) {
    return fract(sin(dot(floor(p * 55.0), vec3(12.9, 78.2, 37.7))) * 43758.5);
}

void fragment() {
    vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
    vec3 n = normalize(wnormal);
    float ndv = abs(dot(n, view));
    float ndl = abs(dot(n, normalize(flash_pos + vec3(0.1, -0.35, 0.0) - wpos)));
    vec3 light = vec3(0.13, 0.17, 0.27) * (0.5 + 0.5 * ndv);
    light += vec3(1.15, 1.02, 0.86) * flashlight(wpos) * 0.6 * pow(ndl, 1.4);
    vec3 c = COLOR.rgb * light * (0.95 + 0.1 * grain(lpos)) + vec3(0.05, 0.1, 0.19) * pow(1.0 - ndv, 3.0);
    // Mata (alpha = 1) menyala dalam gelap.
    c = mix(c, COLOR.rgb * 1.6, step(0.5, COLOR.a));
    c = pow(c, vec3(2.2));
    ALBEDO = grade(mix(c, fogged(c, wpos, CAMERA_POSITION_WORLD), 0.6));
}
