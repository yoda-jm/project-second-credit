shader_type spatial;
// Marble Drift: the player's marble, a cat's eye. The ray that enters the glass is followed through it: it bends, crosses the
// twisted vanes of coloured glass and a few bubbles, and leaves bent again towards the course or the room behind. The steel
// marble that hunts it mirrors both. Everything is worked out here, so nothing else lights it. CC BY-SA 4.0.
render_mode unshaded, cull_back;
#include "res://games/marbledrift/shaders/drift.gdshaderinc"
uniform bool steel = false;
uniform float floor_y = 0.0;                // the course under the marble
uniform vec3 vane_a : source_color = vec3(0.02, 0.25, 0.75);
uniform vec3 vane_b : source_color = vec3(0.95, 0.75, 0.1);
uniform vec3 vane_c : source_color = vec3(0.9, 0.9, 0.86);
uniform sampler2D t_detail : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

// what a ray leaving the marble at p (from its centre, world axes) meets
vec3 meets(vec3 c, vec3 p, vec3 d, float lod) {
	vec3 o = c + p;
	if (d.y < -0.02) {
		float t = (floor_y - o.y) / d.y;
		if (t > -0.05) {
			vec2 q = o.xz + d.xz * max(t, 0.0);
			vec4 s = seen_course(q);
			if (s.a > 0.0) {
				float r = length(q - c.xz);
				float near = 1.0 - exp(-r * 4.0) * 0.75;       // its own shade
				return mix(s.rgb * near, env(d, lod + 1.0), smoothstep(14.0, 30.0, r));
			}
		}
		return env(d, max(lod, 4.0)) * 0.7;
	}
	return env(d, lod);
}

void fragment() {
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 n = normalize(wpos - c);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	mat3 turn = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	vec3 ln = n * turn;                       // on the marble itself
	vec3 col;
	if (steel) {
		vec3 b = abs(ln);
		vec3 w = pow(b, vec3(5.0));
		w /= w.x + w.y + w.z;
		vec3 det = texture(t_detail, ln.zy * 0.8).rgb * w.x + texture(t_detail, ln.xz * 0.8).rgb * w.y + texture(t_detail, ln.xy * 0.8).rgb * w.z;
		float groove = smoothstep(0.075, 0.06, abs(ln.y));                    // a band of brass let into it
		float lip = smoothstep(0.012, 0.0, abs(abs(ln.y) - 0.068));
		vec3 m = normalize(n + turn * vec3(0.0, sign(ln.y) * lip * 0.35, 0.0));
		vec3 r = reflect(v, m);
		float f = pow(1.0 - clamp(dot(-v, m), 0.0, 1.0), 5.0);
		vec3 tint = mix(vec3(0.30, 0.31, 0.33), vec3(0.72, 0.47, 0.18), groove);
		tint = mix(tint, vec3(1.0), f);
		col = meets(c, n * R, r, 0.6 + det.g * 1.5 + det.r * 1.2 + groove * 1.5) * tint * (1.0 - lip * 0.6);
		float glint = pow(max(dot(r, sun_dir), 0.0), 900.0) * 30.0 + pow(max(dot(r, sun_dir), 0.0), 60.0) * 0.35 * (1.0 + det.r * 2.0);
		col += sun_col * glint * tint;
		col *= 1.0 + det.r * 0.12;
	} else {
		const float IOR = 1.5;
		vec3 r = reflect(v, n);
		float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 5.0);
		vec3 d = refract(v, n, 1.0 / IOR);
		float len = 2.0 * -dot(n, d);           // through the unit sphere
		vec3 lo = ln, ld = d * turn;
		vec3 through = vec3(1.0), gather = vec3(0.0);
		vec3 lsun = sun_dir * turn;
		const int N = 44;
		float st = len / float(N);
		float jit = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))));
		for (int i = 0; i < N; i++) {
			vec3 q = lo + ld * st * (float(i) + 0.3 + 0.4 * jit);
			float a = q.z * 1.9;                                    // the twist given while the glass was hot
			vec2 s = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q.xy;
			float w = 0.52 * sqrt(max(1.0 - q.z * q.z * 1.25, 0.0));
			float ripple = 0.05 * sin(s.x * 7.0 + q.z * 5.0);
			float th = 0.03 * (1.0 - 0.6 * abs(s.x) / 0.7);
			float in1 = smoothstep(th + st * 0.5, th, abs(s.y + ripple)) * smoothstep(w, w - 0.05, abs(s.x));
			float in2 = smoothstep(th + st * 0.5, th, abs(s.x - ripple)) * smoothstep(w * 0.7, w * 0.7 - 0.05, abs(s.y));
			vec3 cc = mix(LIN(vane_a), LIN(vane_c), smoothstep(0.26, 0.30, abs(s.x)));
			cc = mix(cc, LIN(vane_b), step(in1, in2));
			float o = clamp(max(in1, in2), 0.0, 1.0) * 0.6;
			if (o > 0.01) {
				vec3 g = in1 > in2 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
				float side = 0.55 + 0.45 * abs(dot(vec3(cos(a) * g.x - sin(a) * g.y, sin(a) * g.x + cos(a) * g.y, 0.0), lsun));
				gather += through * cc * (sun_col * side * 0.8 + amb_col * 0.9) * o;
				through *= 1.0 - o;
			}
		}
		// a few seeds of air
		for (int i = 0; i < 5; i++) {
			vec2 h1 = hash2(vec2(float(i), 1.7)), h2 = hash2(vec2(float(i), 8.1));
			vec3 b = (vec3(h1, h2.x) - 0.5) * 1.1;
			float br = 0.018 + 0.03 * h2.y;
			vec3 e = b - lo;
			float m = length(e - ld * dot(e, ld)) / br;
			if (m < 1.0 && dot(e, ld) > 0.0) { gather += through * smoothstep(0.55, 0.95, m) * 0.5 * amb_col; through *= 1.0 - 0.5 * smoothstep(0.6, 1.0, m); }
		}
		vec3 p2 = n + d * len;                    // where it leaves
		vec3 out_d = refract(d, -p2, IOR);
		vec3 back = dot(out_d, out_d) < 0.5 ? env(reflect(d, -p2), 2.0) * 0.6 : meets(c, p2 * R, out_d, 0.8);
		vec3 clear = exp(-len * (vec3(1.0) - LIN(glass_col)) * 0.35);
		col = (gather + back * through) * clear * (1.0 - f);
		// the sun shines through and lights the far side from inside
		float focus = pow(max(dot(normalize(n + v * 0.2), -sun_dir), 0.0), 3.0);
		col += LIN(glass_col) * sun_col * focus * 0.35 * through;
		col += meets(c, n * R, r, 0.3) * f;
		col += sun_col * pow(max(dot(r, sun_dir), 0.0), 1400.0) * 45.0;
	}
	ALBEDO = OUT(min(col, vec3(24.0)));
}
