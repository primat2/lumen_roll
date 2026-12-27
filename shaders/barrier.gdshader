shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform vec4 barrier_color : source_color = vec4(1.0, 0.67, 0.38, 0.82);
uniform float strength = 1.0;

void fragment() {
	float ripple = 0.5 + 0.28 * sin(UV.y * 30.0 + TIME * 2.4);
	ripple += 0.22 * sin(UV.x * 24.0 - TIME * 1.7);
	float diamonds = abs(sin((UV.x + UV.y) * 19.0)) * abs(sin((UV.x - UV.y) * 19.0));
	float edge = smoothstep(0.0, 0.1, UV.x) * smoothstep(0.0, 0.1, 1.0 - UV.x);
	edge *= smoothstep(0.0, 0.09, UV.y) * smoothstep(0.0, 0.09, 1.0 - UV.y);
	float veins = smoothstep(0.42, 0.95, diamonds) * 0.25;
	vec3 glow = barrier_color.rgb * (0.65 + ripple * 0.7 + veins);
	ALBEDO = glow;
	EMISSION = glow * 1.6;
	ALPHA = barrier_color.a * (0.28 + ripple * 0.35 + veins) * edge * strength;
}
