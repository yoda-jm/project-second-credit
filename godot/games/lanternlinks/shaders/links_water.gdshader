// Lantern Links garden water: a still pond (or the ravine's stream). Two scrolling ripple layers for the normal,
// a deep teal body that shows the sky and the lanterns in it (screen-space reflections do the rest), a brighter
// fresnel rim, and a slow current for streams (flow). Rings spread where the ball goes in (splash_*).
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.012, 0.022, 0.012);
uniform vec3 shallow : source_color = vec3(0.035, 0.05, 0.025);
uniform float flow = 0.0;
uniform vec3 splash_pos = vec3(0.0, -100.0, 0.0);
uniform float splash_t = 10.0;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

// small waves from many sides, never in step
float height(vec2 p, float t) {
	float h = 0.0;
	float a = 0.4, f = 5.0;
	for (int i = 0; i < 6; i++) {
		float an = float(i) * 2.4 + 0.7;
		vec2 d = vec2(cos(an), sin(an));
		h += a * sin(dot(p, d) * f + t * (0.8 + float(i) * 0.27) + flow * t * 3.0 * d.y + 1.5 * sin(dot(p, d.yx) * f * 0.4 + t * 0.3));
		a *= 0.66; f *= 1.55;
	}
	h *= 0.12 * (0.4 + 0.6 * vnoise(p * 1.3 + t * 0.1));
	float d = distance(p, splash_pos.xz);
	float ring = sin(d * 40.0 - splash_t * 14.0) * exp(-splash_t * 1.5) * smoothstep(splash_t * 0.9 + 0.1, splash_t * 0.9 - 0.2, d);
	return h + ring * 0.6;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME;
	vec2 p = wpos.xz;
	float e = 0.01;
	float h0 = height(p, t);
	float hx = height(p + vec2(e, 0.0), t) - h0;
	float hz = height(p + vec2(0.0, e), t) - h0;
	NORMAL_MAP = normalize(vec3(-hx * 3.5, -hz * 3.5, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	ALBEDO = mix(deep, shallow, 0.3 + 0.4 * h0);
	ROUGHNESS = 0.13;
	METALLIC = 0.0;
	SPECULAR = 0.35;
}
