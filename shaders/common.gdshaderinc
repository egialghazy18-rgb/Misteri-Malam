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

// Color grading sinematik: kurva film, bayangan teal, highlight jingga.
vec3 grade(vec3 c) {
    c *= exposure * 1.08;
    // Kurva film: highlight menggulung halus, tidak putih pecah.
    c = clamp(c * (2.35 * c + 0.14) / (c * (2.2 * c + 0.78) + 0.15), 0.0, 1.0);
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
    // Bayangan dipudarkan sedikit, warna terang tetap hidup.
    c = mix(vec3(l), c, mix(0.68, 1.04, smoothstep(0.01, 0.3, l)));
    c *= mix(vec3(0.82, 1.0, 1.13), vec3(1.1, 1.0, 0.86), smoothstep(0.012, 0.32, l));
    // Hitam tidak mati total, khas film.
    c += vec3(0.0006, 0.0022, 0.0032) * (1.0 - smoothstep(0.0, 0.08, l));
    c = mix(c, c * c * (3.0 - 2.0 * c), 0.18);  // kontras sinematik lembut
    return max(c, vec3(0.0));
}
