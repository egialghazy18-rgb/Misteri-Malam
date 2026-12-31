shader_type canvas_item;

uniform float strength = 1.0;
uniform float blackout = 0.0;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
    float tick = floor(TIME * 30.0);
    // Garis-garis layar rusak.
    float band = step(0.93, hash(vec2(floor(UV.y * 38.0), tick)));
    float grain = hash(floor(UV * vec2(420.0, 190.0)) + tick);
    // Tepi layar memerah.
    float edge = smoothstep(0.28, 0.72, distance(UV, vec2(0.5)));
    vec3 c = mix(vec3(grain), vec3(0.45, 0.0, 0.02), edge);
    c = mix(c, vec3(0.8, 0.85, 0.9), band);
    float a = (grain * 0.13 + band * 0.3 + edge * 0.75) * strength;
    COLOR = mix(vec4(c, a), vec4(0.0, 0.0, 0.0, 1.0), blackout);
}
