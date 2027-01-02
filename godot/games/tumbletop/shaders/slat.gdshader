shader_type spatial;
// The three-sided slats in the top of every cube, like an old revolving sign: each face of a slat carries a strip of one picture
// (plain, ringed, starred in gold), and turning all six changes it. INSTANCE_CUSTOM: turn, gleam, the slat's place in its
// cube, a number for the wood.
uniform sampler2D t_wood : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 c0 : source_color; uniform vec3 c1 : source_color; uniform vec3 c2 : source_color;
uniform vec3 gold : source_color = vec3(0.98, 0.72, 0.30);
varying vec2 q; varying float face; varying float gleam; varying float seed; varying float along;

void vertex() {
	float a = INSTANCE_CUSTOM.x, c = cos(a), s = sin(a);
	mat2 r = mat2(vec2(c, s), vec2(-s, c));
	VERTEX.yz = r * VERTEX.yz; NORMAL.yz = r * NORMAL.yz; TANGENT.yz = r * TANGENT.yz;
	face = UV2.x; gleam = INSTANCE_CUSTOM.y; seed = INSTANCE_CUSTOM.w;
	q = vec2(UV.x, INSTANCE_CUSTOM.z + UV.y); along = UV.y;
}

float star(vec2 p, float n, float a, float b) {        // < 0 inside a star of n points, a its points, b its hollows
	float an = 3.14159265 / n, t = mod(atan(p.x, p.y) + an, 2.0 * an) - an;
	vec2 v = length(p) * vec2(cos(t), abs(sin(t)));
	vec2 e = b * vec2(cos(an), sin(an)) - vec2(a, 0.0), d = v - vec2(a, 0.0);
	return dot(d, normalize(vec2(e.y, -e.x)));
}

void fragment() {
	vec2 w = vec2(q.x * 0.9 + seed * 3.1, q.y * 0.9 + seed * 7.7);
	vec3 grain = texture(t_wood, w).rgb; float g = dot(grain, vec3(0.33)) / 0.81;
	vec3 wear = texture(t_detail, w * 0.8).rgb;
	float px = fwidth(q.x) + fwidth(q.y) + 1e-5;
	int k = int(face + 0.5);
	vec3 base = k == 0 ? c0 : k == 1 ? c1 : c2;
	float b = max(abs(q.x), abs(q.y));
	float ink = 0.0;                                     // gold leaf
	if (k == 2) {
		ink = 1.0 - smoothstep(-px, px, star(q, 8.0, 0.37, 0.155));
		ink = max(ink, 1.0 - smoothstep(0.009, 0.009 + px, abs(b - 0.415)));
	} else if (k == 1) {
		ink = 1.0 - smoothstep(0.013, 0.013 + px, abs(length(q) - 0.25));
		ink = max(ink, 1.0 - smoothstep(0.006, 0.006 + px, abs(b - 0.415)));
	} else {
		ink = 0.55 * (1.0 - smoothstep(0.006, 0.006 + px, abs(b - 0.415)));
	}
	float worn = smoothstep(0.55, 1.0, wear.r + 0.35 * smoothstep(0.055, 0.073, abs(along)));
	vec3 col = base * mix(0.8, 1.12, clamp((g - 0.7) * 1.8, 0.0, 1.0));
	col = mix(col, vec3(0.34, 0.22, 0.12) * g, worn * 0.55);
	ink *= 1.0 - 0.6 * worn;
	col = mix(col, gold, ink);
	col *= mix(1.0, 0.45, smoothstep(0.064, 0.076, abs(along)));   // the joint
	ALBEDO = col * 0.62; METALLIC = ink * 0.35; SPECULAR = 0.12;
	ROUGHNESS = mix(mix(0.42, 0.6, wear.g), 0.38, ink);
	NORMAL_MAP = texture(t_nrm, w).rgb; NORMAL_MAP_DEPTH = 0.45;
	EMISSION = col * gleam * 0.9;
}
