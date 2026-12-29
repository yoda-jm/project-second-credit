shader_type spatial;
// A spectator close by: a full model, its coat and hat dyed like its photograph (fan_far.gdshader).
uniform int part = 0;           // 0 the coat, 1 hat and scarf, 2 the face, 3 a colour of its own
uniform vec3 own : source_color = vec3(0.1);
uniform sampler2D t_skin : source_color, filter_linear_mipmap;
uniform sampler2D t_folds : filter_linear_mipmap, repeat_enable;
uniform float far_cut = 13.0;
uniform float hop = 1.0;
varying flat vec3 dye;
varying float shade;
varying flat float seen;
varying vec3 rest;

void vertex() {
	float luck = fract(INSTANCE_CUSTOM.a * 12.0);
	float t = TIME * (0.85 + luck * 0.4) + luck * 57.0;
	rest = VERTEX;
	VERTEX.x += sin(t * 1.3) * 0.012 * VERTEX.y;
	VERTEX.y += 0.012 * hop * abs(sin(t * 7.0));
	shade = COLOR.a;
	dye = part == 0 ? COLOR.rgb : (part == 1 ? INSTANCE_CUSTOM.rgb : vec3(1.0));
	seen = 1.0 - smoothstep(far_cut - 0.01, far_cut + 0.01, distance(MODEL_MATRIX[3].xyz + vec3(0.0, 1.04, 0.0), INV_VIEW_MATRIX[3].xyz));
}

void fragment() {
	if (seen < 1.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) <= 1.0 - seen) {
		discard;
	}
	ALBEDO = part == 2 ? texture(t_skin, UV).rgb * vec3(1.03, 0.9, 0.88) : (part == 3 ? own : dye * 0.95);
	float ao = mix(0.32, 1.0, smoothstep(0.05, 0.85, shade));
	ALBEDO *= mix(1.0, ao, 0.75);
	AO = ao;
	vec2 f = texture(t_folds, vec2(rest.x + rest.z, rest.y) * vec2(2.4, 5.0)).rg - 0.5;
	if (part != 2) {
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		NORMAL = normalize(NORMAL - up * f.y * 1.1 - cross(up, NORMAL) * f.x * 1.1);
	}
	ROUGHNESS = part == 2 ? 0.55 : 0.88;
	SPECULAR = 0.3;
}
