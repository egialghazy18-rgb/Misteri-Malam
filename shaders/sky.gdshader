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
    // Bintang bulat di kisi 3D, tidak membentuk garis.
    vec3 cell = floor(EYEDIR * 90.0);
    vec3 seed = fract(cell * vec3(0.1031, 0.1030, 0.0973));
    seed += dot(seed, seed.yxz + 33.33);
    vec3 pick = fract((seed.xxy + seed.yxx) * seed.zyx);
    float dot_size = length(fract(EYEDIR * 90.0) - 0.5 - (pick - 0.5) * 0.5);
    float star = step(0.93, pick.x) * (1.0 - smoothstep(0.08, 0.2, dot_size)) * step(0.1, up);
    c += vec3(star * (0.25 + 0.5 * pick.y)) * (1.0 - smoothstep(0.4, 0.7, cloud));
    vec3 moon_dir = normalize(vec3(-0.25, 0.35, -0.9));
    float m = dot(EYEDIR, moon_dir);
    c += moon_color * pow(max(m, 0.0), 90.0) * 0.28;
    vec3 right = normalize(cross(moon_dir, vec3(0.0, 1.0, 0.0)));
    vec2 face = vec2(dot(EYEDIR, right), dot(EYEDIR, cross(right, moon_dir))) / 0.045;
    float disc = (1.0 - smoothstep(0.92, 1.0, length(face))) * step(0.9, m);
    float crater = noise(face * 2.3 + 4.0) * 0.6 + noise(face * 6.0) * 0.4;
    c = mix(c, moon_color * (0.55 + 0.45 * smoothstep(0.25, 0.75, crater)) * (1.0 - 0.25 * dot(face, face)), disc);
    c = mix(c, c * 0.45 + horizon * 0.25, smoothstep(0.5, 0.8, cloud) * up);
    COLOR = c;
}
