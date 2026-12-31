global uniform vec3 flash_pos;
global uniform vec3 flash_dir;
global uniform float flash_on;
global uniform vec3 fog_color;
global uniform float fog_density;
global uniform float exposure;

float flashlight(vec3 wpos) {
    vec3 d = wpos - flash_pos;
    float dist = length(d);
    float cone = smoothstep(0.78, 0.99, dot(d / max(dist, 0.001), flash_dir));
    float att = clamp(1.0 - dist / 26.0, 0.0, 1.0);
    return flash_on * cone * att * att * 4.0;
}

vec3 fogged(vec3 c, vec3 wpos, vec3 cam) {
    float f = 1.0 - exp(-fog_density * length(wpos - cam));
    f *= 1.0 - 0.3 * clamp(wpos.y / 8.0, 0.0, 1.0);
    return mix(c, fog_color, f);
}

// Color grading sinematik: bayangan kebiruan, highlight hangat.
vec3 grade(vec3 c) {
    c *= exposure;
    c = c / (1.0 + c * 0.35);
    float l = dot(c, vec3(0.299, 0.587, 0.114));
    c = mix(vec3(l), c, 1.12);
    c *= mix(vec3(0.86, 1.0, 1.18), vec3(1.1, 1.0, 0.88), smoothstep(0.02, 0.35, l));
    return max(c, vec3(0.0));
}
