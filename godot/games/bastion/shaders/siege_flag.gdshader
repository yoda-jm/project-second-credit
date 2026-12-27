shader_type spatial;
// A small flag: woven cloth that streams from its pole (UV.x 0 at the pole), plain, or barred and bordered in a second colour.
render_mode cull_disabled;
uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 ground_col : source_color = vec3(0.1, 0.2, 0.5);
uniform vec3 mark_col : source_color = vec3(0.8, 0.75, 0.6);
uniform int mark = 1;               // 0 plain, 1 barred, two tails
uniform float size = 0.3;

void vertex() {
	float t = TIME * 5.0 + dot(MODEL_MATRIX[3].xz, vec2(1.7, 2.3));
	float k = UV.x;
	float q = k * 6.0 - t;
	VERTEX.z += sin(q) * 0.13 * k * size + sin(q * 1.7 + UV.y * 2.0) * 0.05 * k * size;
	VERTEX.y -= k * k * 0.16 * size;
	float d = cos(q) * 6.0 * 0.13 * k * 0.6;
	NORMAL = normalize(vec3(-d, 0.0, 1.0));
}

void fragment() {
	if (mark == 1 && UV.x > 0.78 + 0.22 * abs(UV.y - 0.5) * 2.0) { discard; }      // cut in two tails
	float y = abs(UV.y - 0.5);
	float c = mark == 1 ? max(1.0 - smoothstep(0.13, 0.145, y), smoothstep(0.43, 0.445, y)) : 0.0;
	c = mark == 1 ? max(c, 1.0 - smoothstep(0.03, 0.04, UV.x)) : c;
	vec3 wv = texture(weave, UV * vec2(1.6, 1.0) * size * 3.0).rgb;
	float l = dot(wv, vec3(0.33));
	ALBEDO = mix(ground_col, mark_col, c) * (0.4 + 1.25 * l);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = ALBEDO * 0.5;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
