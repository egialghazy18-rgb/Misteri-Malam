shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/common.gdshaderinc"

uniform float studio = 0.0;  // 1 = pencahayaan pratinjau di lobby

varying vec3 wpos;
varying vec3 wnormal;
varying vec3 lpos;

void vertex() {
    lpos = VERTEX;
    wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float hash(vec3 p) {
    return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float noise3(vec3 p) {
    vec3 i = floor(p);
    vec3 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
        mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
    float stuff = COLOR.a;
    vec3 c = COLOR.rgb;
    vec3 view = normalize(CAMERA_POSITION_WORLD - wpos);
    vec3 n = normalize(wnormal);
    if (dot(n, view) < 0.0) {
        n = -n;
    }
    // Tekstur per bahan.
    float rough = 0.0;
    float shine = 8.0;
    if (stuff < 0.12) {
        // Anyaman kain; diredam saat jauh supaya tidak berkedip.
        float fine = clamp(1.0 - length(wpos - CAMERA_POSITION_WORLD) / 4.0, 0.0, 1.0);
        float weave = sin((lpos.x + lpos.z) * 900.0) * sin(lpos.y * 900.0);
        c *= 1.0 + weave * 0.16 * fine + (noise3(lpos * 60.0) - 0.5) * 0.28 + (noise3(lpos * 14.0) - 0.5) * 0.2;
        rough = 0.04;
    } else if (stuff < 0.37) {
        float grain = noise3(lpos * vec3(190.0, 60.0, 190.0));
        c *= 0.86 + grain * 0.3;
        rough = 0.22 * (0.4 + grain);
        shine = 18.0;
    } else if (stuff < 0.62) {
        c *= 0.95 + noise3(lpos * 260.0) * 0.1;
        rough = 0.1;
        shine = 14.0;
    } else {
        c *= 0.9 + noise3(lpos * 300.0) * 0.2;
        rough = 0.9;
        shine = 40.0;
    }
    vec3 to_flash = flash_pos + vec3(0.1, -0.35, 0.0) - wpos;
    vec3 l = normalize(mix(to_flash, vec3(0.7, 0.55, -1.0), studio));
    float power = mix(flashlight(wpos) * 0.6, 1.0, studio);
    float ndl = max(dot(n, l), 0.0);
    // Kulit tidak gelap mendadak di sisi bayangan.
    float soft = (stuff > 0.37 && stuff < 0.62) ? max((dot(n, l) + 0.35) / 1.35, 0.0) : ndl;
    float edge = pow(1.0 - max(dot(n, view), 0.0), 3.0);
    vec3 light = mix(vec3(0.15, 0.2, 0.3), vec3(0.2, 0.22, 0.28), studio) * (0.65 + 0.35 * n.y);
    light += vec3(1.18, 1.0, 0.82) * power * soft;
    vec3 col = c * light;
    col += vec3(1.0, 0.9, 0.75) * pow(max(dot(n, normalize(l + view)), 0.0), shine) * rough * min(power, 1.4);
    col += mix(vec3(0.04, 0.09, 0.17), vec3(0.08, 0.3, 0.38), studio) * edge;
    col = pow(max(col, vec3(0.0)), vec3(2.2));
    ALBEDO = grade(mix(col, fogged(col, wpos, CAMERA_POSITION_WORLD), 0.6 * (1.0 - studio)));
}
