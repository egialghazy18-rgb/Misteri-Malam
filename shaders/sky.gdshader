shader_type sky;

uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 moon_color : source_color;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void sky() {
    float up = clamp(EYEDIR.y, 0.0, 1.0);
    vec3 c = mix(horizon, top, pow(up, 0.5));
    vec2 p = EYEDIR.xz / (EYEDIR.y + 0.25);
    float cloud = noise(p * 2.0) * 0.65 + noise(p * 6.0) * 0.35;
    float star = step(0.996, hash(floor(p * 160.0))) * step(0.1, up);
    c += vec3(star * 0.5) * (1.0 - smoothstep(0.4, 0.7, cloud));
    float m = dot(EYEDIR, normalize(vec3(-0.25, 0.35, -0.9)));
    c += moon_color * pow(max(m, 0.0), 60.0) * 0.35;
    if (m > 0.9985) {
        c = moon_color * (0.75 + 0.25 * noise(EYEDIR.xy * 90.0));
    }
    c = mix(c, c * 0.45 + horizon * 0.25, smoothstep(0.5, 0.8, cloud) * up);
    COLOR = c;
}
