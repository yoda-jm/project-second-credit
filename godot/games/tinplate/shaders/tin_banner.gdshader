shader_type spatial;
// Tinplate Turbo trackside board: a printed tin sign in two colours with a chequered border, chipped and rusting at its
// edges. Ours (CC BY-SA 4.0).
uniform sampler2D chip : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform vec3 col_a : source_color = vec3(0.72, 0.5, 0.08);
uniform vec3 col_b : source_color = vec3(0.06, 0.15, 0.4);
uniform float place = 0.0;

void fragment() {
	vec2 uv = UV * vec2(3.0, 2.0);            // a box's own face
	uv = fract(uv);
	vec2 q = vec2(uv.x * 3.2, uv.y * 0.55) + place;
	float band = step(0.5, fract(uv.x * 3.0 + uv.y * 0.6));
	vec3 col = mix(col_a, col_b, band);
	float edge = step(uv.y, 0.12) + step(0.88, uv.y);
	col = mix(col, vec3(mod(floor(uv.x * 40.0) + floor(uv.y * 8.0), 2.0) * 0.6 + 0.03), edge);
	float big = texture(cloud, q * 0.4).r;
	float rim = smoothstep(0.03, 0.0, min(min(uv.x * 5.0, (1.0 - uv.x) * 5.0), min(uv.y, 1.0 - uv.y)));
	float bare = smoothstep(0.62, 0.7, texture(chip, q * 0.8).r * 0.6 + big * 0.4 + rim * 0.25);
	col *= 0.75 + 0.45 * big;
	ALBEDO = mix(col, mix(vec3(0.45), vec3(0.17, 0.07, 0.03), smoothstep(0.4, 0.6, big)), bare);
	METALLIC = bare * 0.6;
	ROUGHNESS = 0.3 + 0.3 * big;
}
