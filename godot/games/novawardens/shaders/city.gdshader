shader_type spatial;
// Nova Wardens: the city under the arena, by night, from high above: towers by the hundred, each window lit or not, roofs edged
// with light, and far down the streets with their traffic. It lies in its own space, turned with its node: up there is towards us here. INSTANCE_CUSTOM: seed, how it is edged. ground = 1: the streets.
// It keeps in the dark, so that the game stands out. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define OUT(c) (c)
#endif
uniform vec3 neon_a = vec3(0.05, 0.55, 1.0);
uniform vec3 neon_b = vec3(1.0, 0.08, 0.55);
uniform float ground = 0.0;
uniform float pitch = 9.0;
uniform float low = -95.0;
uniform float bright = 1.0;
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float alarm = 0.0;
varying vec3 wpos;
varying vec3 real;
varying vec3 wnrm;
varying vec3 lpos;
varying flat vec3 size;
varying flat vec4 own;
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void vertex() {
	real = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wpos = vec3(real.x - 5.6, real.z, 6.4 - real.y);
	wnrm = NORMAL;
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lpos = VERTEX * size;
	own = INSTANCE_CUSTOM;
}
// Cars on one street: across it, and along it.
vec3 cars(float across, float along, float id) {
	vec3 s = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		float way = i == 0 ? 1.0 : -1.0;
		float lane = exp(-pow((across - way * 0.55) / 0.16, 2.0));
		float at = along * way + TIME * (3.0 + 2.0 * hash(vec2(id, float(i)))) ;
		float k = floor(at / 2.2);
		float f = fract(at / 2.2) - 0.5;
		float there = step(0.35, hash(vec2(k, id + float(i) * 7.0)));
		s += (i == 0 ? vec3(1.0, 0.85, 0.62) : vec3(1.0, 0.10, 0.05)) * lane * there * exp(-f * f * 60.0) * 1.5;
		s += (i == 0 ? vec3(1.0, 0.75, 0.45) : vec3(1.0, 0.14, 0.06)) * lane * 0.10;
	}
	return s;
}
void fragment() {
	vec3 haze = neon_a * 0.022 + neon_b * 0.020 + vec3(0.003, 0.004, 0.010);
	vec3 c = vec3(0.0);
	if (ground > 0.5) {
		vec2 g = wpos.xz / pitch;
		vec2 f = (fract(g + 0.5) - 0.5) * pitch;
		vec2 id = floor(g + 0.5);
		c = vec3(0.004, 0.005, 0.009);
		c += cars(f.x, wpos.z, id.x) * step(abs(f.x), 1.3) + cars(f.y, wpos.x, id.y + 40.0) * step(abs(f.y), 1.3);
		float lamp = exp(-dot(abs(f) - 1.2, abs(f) - 1.2) * 1.2);
		c += vec3(1.0, 0.62, 0.28) * (0.03 * (step(abs(f.x), 1.5) + step(abs(f.y), 1.5)) + 0.25 * lamp);
	} else if (wnrm.y > 0.5) {
		vec2 e = size.xz * 0.5 - abs(lpos.xz);
		float edge = min(e.x, e.y);
		float plant = texture(t_detail, wpos.xz * 0.11 + own.x).b;
		c = vec3(0.010, 0.012, 0.018) * (0.6 + plant) * (edge < 0.35 ? 1.7 : 1.0);
		vec2 cell = floor(lpos.xz / 0.8);
		c *= mix(1.0, 1.9, step(0.8, hash(cell + own.x * 91.0)));                       // machines on the roof
		vec3 trim = fract(own.x * 7.7) < 0.5 ? neon_a : neon_b;
		c += trim * own.y * (smoothstep(0.16, 0.05, abs(edge - 0.18)) * 0.75 + exp(-edge * 2.2) * 0.10);
		float beacon = step(0.93, fract(own.x * 13.3)) * (0.4 + 0.6 * step(0.5, fract(TIME * 0.6 + own.x * 5.0)));
		c += vec3(1.0, 0.05, 0.03) * beacon * exp(-dot(lpos.xz, lpos.xz) * 7.0) * 1.6;
	} else {
		float u = abs(wnrm.x) > 0.5 ? lpos.z : lpos.x;
		float h = lpos.y + size.y * 0.5;
		vec2 w = vec2(u / 0.55, h / 0.95);
		vec2 id = floor(w);
		vec2 f = fract(w);
		float k = hash(id + own.x * 311.0 + wnrm.xz * 17.0);
		float row = hash(vec2(id.y, own.x * 97.0));
		float on = step(row > 0.86 ? 0.15 : 0.70, k);
		float pane = smoothstep(0.10, 0.22, f.x) * smoothstep(0.92, 0.80, f.x) * smoothstep(0.22, 0.32, f.y) * smoothstep(0.90, 0.80, f.y);
		vec3 lamp = mix(vec3(1.0, 0.60, 0.26), mix(vec3(0.55, 0.80, 1.0), neon_a, 0.4), step(0.55, fract(own.x * 5.3 + row * 0.35)));
		c = vec3(0.006, 0.007, 0.012) + lamp * on * pane * (0.25 + 0.75 * fract(k * 37.0)) * 0.42;
		float fin = exp(-pow((abs(u) - (abs(wnrm.x) > 0.5 ? size.z : size.x) * 0.5 + 0.10) / 0.09, 2.0));
		c += (fract(own.x * 7.7) < 0.5 ? neon_a : neon_b) * fin * own.y * 0.45;                    // light up its corners
	}
	float deep = clamp((-20.0 - wpos.y) / (-20.0 - low), 0.0, 1.0);
	c = mix(c, haze + c * 0.25, 0.35 + smoothstep(0.1, 1.0, deep) * 0.6);        // the air between, lit from below
	float away = length(real - CAMERA_POSITION_WORLD);                               // towards the horizon all runs together into its glow
	vec3 rim = (neon_a * 0.10 + neon_b * 0.13 + vec3(0.03, 0.018, 0.02));
	if (ground > 0.5 && away > 170.0) {                                              // the rest of the city: lights beyond counting
		vec2 q = wpos.xz / 5.0;
		vec2 id = floor(q);
		float k = hash(id);
		vec2 f = fract(q) - 0.5;
		vec3 dot_col = k > 0.97 ? neon_b * 3.0 : k > 0.94 ? neon_a * 3.0 : vec3(1.0, 0.66, 0.34);
		c = mix(c, dot_col * step(0.45, k) * exp(-dot(f, f) * 14.0) * 1.1 * hash(id + 5.0), smoothstep(170.0, 230.0, away));
	}
	c = mix(c, rim, 1.0 - exp(-max(away - 190.0, 0.0) / 420.0));
	c = mix(c, vec3(dot(c, vec3(0.5, 0.4, 0.3))) * vec3(1.5, 0.10, 0.07), alarm * 0.75);
	ALBEDO = OUT(c * bright);
}
