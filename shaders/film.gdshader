shader_type canvas_item;

// Vignette lonjong dan butiran film halus.
void fragment() {
    vec2 d = (UV - 0.5) * vec2(1.0, 1.15);
    float v = smoothstep(0.28, 0.78, length(d));
    float g = fract(sin(dot(floor(FRAGCOORD.xy / 1.5) + fract(TIME * 7.0) * 61.0, vec2(12.9898, 78.233))) * 43758.5453);
    COLOR = vec4(mix(vec3(g * 0.5), vec3(0.0, 0.006, 0.012), v), mix(0.055, 0.82, v));
}
