shader_type spatial;
// The spruce close by: some three hundred bent cards wearing pictures of snowy boughs. Darker below, where the snow does
// not lie and the crown shades itself. It hands over to its photograph (spruce_far) at `far_cut` metres.
render_mode cull_disabled, specular_disabled;

uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_nrm : filter_linear_mipmap, repeat_disable;
uniform float far_cut = 45.0;
uniform bool bark = false;

varying flat float seen;
varying flat float shade;
varying float deep;

float h1(vec2 p) {
	p = fract(p * vec2(0.3183099, 0.3678794) + 0.1) * 17.0;
	return fract(p.x * p.y * (p.x + p.y));
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float dist = distance(INV_VIEW_MATRIX[3].xyz, o + vec3(0.0, length(MODEL_MATRIX[1].xyz) * 5.5, 0.0));
	seen = 1.0 - smoothstep(far_cut - 1.5, far_cut + 1.5, dist);
	float r = length(VERTEX.xz);
	deep = smoothstep(0.0, 1.0, r / max(0.3, 2.3 * (1.0 - VERTEX.y / 12.0)));
	// the boughs stir a little in the wind
	float ph = h1(floor(o.xz * 3.0)) * 6.28;
	VERTEX.xz += vec2(sin(TIME * 1.1 + ph + VERTEX.y), cos(TIME * 0.9 + ph)) * 0.012 * r;
	if (seen <= 0.0) {
		VERTEX = vec3(0.0);
	}
	shade = 0.82 + 0.36 * fract(h1(floor(o.xz * 3.0)) * 7.3);
}

void fragment() {
	vec4 c = texture(t_col, UV);
	if (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) >= seen) {
		c.a = 0.0;
	}
	if (!bark) {
		ALPHA = c.a;
		ALPHA_SCISSOR_THRESHOLD = 0.35;
		ALPHA_ANTIALIASING_EDGE = 0.45;
		ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(t_col, 0));
	} else if (c.a < 0.5) {
		discard;
	}
	float below = FRONT_FACING ? 0.0 : 1.0;
	float ao = mix(0.35, 1.0, deep) * mix(0.55, 1.0, texture(t_nrm, UV).b);
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	float white = smoothstep(0.08, 0.32, c.g);
	ALBEDO = mix(c.rgb * vec3(0.52, 0.64, 0.6), c.rgb * vec3(0.9, 0.95, 1.0), white) * mix(shade, 1.0, white) * mix(1.0, 0.45, below * 0.8) * mix(0.6, 1.0, ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = 0.9;
	BACKLIGHT = c.rgb * 0.16;
}
