shader_type sky;

uniform vec3 top_color : source_color = vec3(0.12, 0.09, 0.28);
uniform vec3 mid_color : source_color = vec3(0.35, 0.24, 0.5);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.62, 0.58);
uniform vec3 bottom_color : source_color = vec3(0.25, 0.2, 0.45);
uniform vec3 sun_color : source_color = vec3(1.0, 0.85, 0.65);

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float height = dir.y;
	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.32, height));
	col = mix(col, top_color, smoothstep(0.22, 0.85, height));
	col = mix(bottom_color, col, smoothstep(-0.28, 0.02, height));

	// A soft late-evening sun low on the horizon.
	vec3 sun_dir = normalize(vec3(-0.55, 0.25, -0.68));
	float sun = max(dot(dir, sun_dir), 0.0);
	col += sun_color * pow(sun, 48.0) * 0.85;
	col += sun_color * pow(sun, 6.0) * 0.16;

	// Tiny storybook stars above the haze.
	vec3 st = dir * 230.0;
	vec3 cell = floor(st);
	float star = step(0.9925, hash13(cell));
	float twinkle = 0.55 + 0.45 * sin(TIME * 1.7 + hash13(cell + 7.0) * 40.0);
	float star_mask = smoothstep(0.18, 0.55, height);
	col += vec3(1.0, 0.92, 0.82) * star * twinkle * star_mask * 0.85;

	// Gentle banded aurora, kept subtle so the island stays the star.
	float band = sin(dir.x * 5.0 + dir.z * 2.5 + sin(dir.y * 7.0) * 0.8);
	col += vec3(0.32, 0.18, 0.52) * smoothstep(0.72, 1.0, band) * 0.12 * star_mask;

	COLOR = col;
}
