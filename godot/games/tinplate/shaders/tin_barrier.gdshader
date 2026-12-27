shader_type spatial;
// Tinplate Turbo barrier: a pressed-tin rail printed in blocks of two colours, chipped to the metal along its folds,
// rubbed black where cars have leaned on it. UV.x across the profile (0 foot, 1 top), UV.y metres along. Ours (CC BY-SA 4.0).
render_mode cull_disabled;
uniform sampler2D chip : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform vec3 col_a : source_color = vec3(0.7, 0.68, 0.61);
uniform vec3 col_b : source_color = vec3(0.5, 0.05, 0.035);
uniform float glow = 0.0;

void fragment() {
	vec2 q = vec2(UV.y, UV.x * 0.6);
	float py = fwidth(UV.y) * 0.5;
	float f = fract(UV.y * 0.5);
	float s = smoothstep(0.5 - py, 0.5 + py, f) - smoothstep(1.0 - py, 1.0, f);
	vec3 col = mix(col_a, col_b, s);
	float big = texture(cloud, q * 0.23).r;
	float c = texture(chip, q * 0.9).r;
	float fold = smoothstep(0.07, 0.0, abs(UV.x - 0.94)) + smoothstep(0.06, 0.0, UV.x) + 0.4 * smoothstep(0.05, 0.0, abs(UV.x - 0.5));
	float bare = smoothstep(0.62, 0.72, c * 0.6 + big * 0.35 + fold * 0.26);
	float rub = smoothstep(0.5, 0.75, big) * smoothstep(0.25, 0.05, abs(UV.x - 0.66)) * smoothstep(0.3, 0.6, texture(detail, q * vec2(0.4, 2.0)).b + 0.2);
	col *= 0.8 + 0.35 * big;
	col = mix(col, vec3(0.03), rub * 0.6);
	col = mix(col, vec3(0.05, 0.04, 0.03), smoothstep(0.35, 0.0, UV.x) * 0.6);
	float rust = bare * smoothstep(0.45, 0.6, texture(cloud, q * 1.7).r);
	ALBEDO = mix(mix(col, vec3(0.5, 0.48, 0.45), bare), vec3(0.16, 0.07, 0.03), rust);
	METALLIC = bare * (1.0 - rust);
	ROUGHNESS = mix(0.26 + 0.25 * big, 0.4 + 0.4 * rust, bare) + texture(detail, q * 1.3).r * 0.2;
	CLEARCOAT = 0.4 * (1.0 - bare);
	CLEARCOAT_ROUGHNESS = 0.15;
	EMISSION = col_b * s * glow * (1.0 - bare);
}
