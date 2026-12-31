shader_type canvas_item;

void fragment() {
    vec2 d = UV - 0.5;
    float v = smoothstep(0.25, 0.75, length(d));
    float g = fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5453);
    COLOR = vec4(vec3(g * 0.25 * (1.0 - v)), mix(0.07, 0.75, v));
}
