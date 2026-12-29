shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// The Compatibility renderer hands colours over as they are on the screen, not as light: there they are turned into light
// on the way in and back on the way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define OUT(c) (c)
#endif
// A cut diamond, followed ray by ray: light enters by the facet we look at, bounces inside off the 57 facets of a round
// brilliant and leaves for the photographed surroundings, split into its colours. The facets are those of the model
// (tools/blender/glimmerdeep_models.py, gem()): girdle radius 1, table up.
uniform sampler2D t_env : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 body : source_color = vec3(0.45, 0.86, 0.95);  // the colour of the stone across one radius
uniform float light = 1.0;
uniform vec3 key_dir = vec3(-0.45, 0.62, 0.64);
uniform vec3 key_col : source_color = vec3(1.0, 0.95, 0.86);
uniform vec3 lamp_pos = vec3(0.0);
uniform vec3 lamp_col : source_color = vec3(1.0, 0.8, 0.5);
uniform float mirror = 0.3;       // how bright what its skin reflects is: the dark of the cave, more than the lit room
uniform int bounces = 6;

varying vec3 op;
varying flat vec3 oc;
varying flat vec3 bx;
varying flat vec3 by;
varying flat vec3 bz;
varying flat vec3 centre;
varying flat vec4 inst;

const float IOR = 2.417;

void vertex() {
	op = VERTEX;
	mat3 m = mat3(MODEL_MATRIX);
	float s = 1.0 / dot(m[0], m[0]);
	oc = (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * m * s;
	bx = normalize(m[0]); by = normalize(m[1]); bz = normalize(m[2]);
	centre = MODEL_MATRIX[3].xyz;
	inst = COLOR;
}

void ring(vec3 o, vec3 d, int n, float start, vec2 slope, float dist, inout float t, inout vec3 hit) {
	for (int i = 0; i < n; i++) {
		float a = (float(i) + start) * 6.2831853 / float(n);
		vec3 f = vec3(slope.x * cos(a), slope.y, slope.x * sin(a));
		float k = dot(f, d);
		if (k > 1e-4) {
			float q = (dist - dot(f, o)) / k;
			if (q < t) { t = q; hit = f; }
		}
	}
}

// where a ray inside the stone meets its skin
float skin(vec3 o, vec3 d, out vec3 f) {
	float t = 9.0;
	f = vec3(0.0, 1.0, 0.0);
	if (d.y > 1e-4) {
		t = (0.302 - o.y) / d.y;
		ring(o, d, 8, 0.0, vec2(0.55919, 0.82904), 0.57577, t, f);
		ring(o, d, 8, 0.5, vec2(0.35837, 0.93358), 0.4905, t, f);
		ring(o, d, 16, 0.5, vec2(0.66262, 0.74896), 0.66766, t, f);
	} else {
		t = 9.0;
	}
	ring(o, d, 8, 0.0, vec2(0.65606, -0.75471), 0.67115, t, f);
	ring(o, d, 16, 0.5, vec2(0.67688, -0.73610), 0.68145, t, f);
	if (d.y <= 1e-4) {
		ring(o, d, 16, 0.5, vec2(0.66262, 0.74896), 0.66766, t, f);
	}
	return max(t, 0.0);
}

vec3 sky(vec3 d, vec3 lamp) {
	vec3 w = bx * d.x + by * d.y + bz * d.z;
	vec2 uv = vec2(atan(w.x, -w.z) / 6.2831853 + 0.5, acos(clamp(w.y, -1.0, 1.0)) / 3.14159265);
	vec3 c = textureLod(t_env, uv, 0.0).rgb;
	c = min(c, vec3(9.0));
	c += LIN(key_col) * (smoothstep(0.95, 0.985, dot(w, key_dir)) * 6.0 + smoothstep(0.7, 0.97, dot(w, key_dir)) * 0.3);
	c += LIN(lamp_col) * smoothstep(0.965, 0.992, dot(w, normalize(lamp + 1e-4))) * 11.0 / (1.0 + dot(lamp, lamp) * 0.12);
	return c;
}

void fragment() {
	vec3 d = normalize(op - oc);
	vec3 o = op;
	vec3 n = normalize(cross(dFdx(op), dFdy(op)));
	if (dot(n, d) > 0.0) { n = -n; }
	vec3 lamp = lamp_pos - centre;
	float c0 = clamp(-dot(n, d), 0.0, 1.0);
	float fr = 0.172 + 0.6 * pow(1.0 - c0, 5.0);
	vec3 col = min(sky(reflect(d, n), lamp), vec3(2.5)) * fr * mirror * mix(vec3(1.0), LIN(body) * 1.1, 0.75);
	vec3 left = vec3(1.0 - fr);
	d = refract(d, n, 1.0 / IOR);
	vec3 absorb = -log(max(LIN(body) * inst.rgb, vec3(0.02)));
	for (int i = 0; i < bounces; i++) {
		vec3 f;
		float t = skin(o, d, f);
		o += d * t;
		left *= exp(-absorb * t * 0.5);
		vec3 a = refract(d, -f, IOR - 0.035);
		vec3 b = refract(d, -f, IOR);
		vec3 c = refract(d, -f, IOR + 0.045);
		if (dot(b, b) > 0.0) {
			float q = 1.0 - clamp(dot(b, f), 0.0, 1.0);
			float back = 0.172 + 0.828 * q * q * q * q * q;
			vec3 e = sky(b, lamp);
			if (dot(a, a) > 0.0) { e.r = sky(a, lamp).r; }
			if (dot(c, c) > 0.0) { e.b = sky(c, lamp).b; }
			col += left * e * (1.0 - back);
			left *= back;
		}
		d = reflect(d, f);
		if (max(left.r, max(left.g, left.b)) < 0.02) { break; }
	}
	col += left * vec3(0.05, 0.08, 0.09);
	ALBEDO = OUT(min(col * light * inst.a, vec3(14.0)));
}
