shader_type spatial;
// Nova Wardens: the city round the bay: windows lit or not, edges and crowns of light, signs that run, and more and more of the
// night's air between us and it. INSTANCE_CUSTOM: seed, how it is edged, sign. It keeps in the dark. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/novawardens/shaders/nova.gdshaderinc"
uniform float bright = 1.0;
varying vec3 wpos;
varying vec3 wnrm;
varying vec3 lpos;
varying flat vec3 size;
varying flat vec4 own;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = NORMAL;
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lpos = VERTEX * size;
	own = INSTANCE_CUSTOM;
}
void fragment() {
	vec3 trim = fract(own.x * 7.7) < 0.5 ? neon_a : neon_b;
	trim = mix(trim, vec3(1.0, 0.03, 0.02), alarm * 0.8);
	float deep = clamp((-wpos.z - 16.0) / 190.0, 0.0, 1.0);
	bool side = abs(wnrm.x) > 0.5;
	float u = side ? lpos.z : lpos.x;
	float wide = side ? size.z : size.x;
	float h = lpos.y + size.y * 0.5;
	float top = size.y * 0.5 - lpos.y;
	vec3 c = vec3(0.007, 0.009, 0.016);
	if (wnrm.y > 0.5) {
		c *= 1.5;
	} else {
		vec2 pitch = mix(vec2(0.24, 0.42), vec2(0.9, 1.5), smoothstep(0.1, 0.8, deep));
		vec2 w = vec2(u, h) / pitch;
		vec2 id = floor(w);
		vec2 f = fract(w);
		float k = hash(id + own.x * 311.0 + wnrm.xz * 17.0);
		float row = hash(vec2(id.y, own.x * 97.0));
		float on = step(row > 0.90 ? 0.2 : 0.66, k);
		float pane = smoothstep(0.08, 0.2, f.x) * smoothstep(0.94, 0.80, f.x) * smoothstep(0.22, 0.34, f.y) * smoothstep(0.92, 0.80, f.y);
		vec3 lamp = mix(vec3(1.0, 0.58, 0.25), mix(vec3(0.55, 0.80, 1.0), neon_a, 0.4), step(0.55, fract(own.x * 5.3 + row * 0.35)));
		c += lamp * on * pane * (0.2 + 0.8 * fract(k * 37.0)) * 0.22;
		float corner = wide * 0.5 - abs(u);
		c += trim * own.y * (exp(-pow((corner - 0.07) / 0.05, 2.0)) * 0.8 + exp(-corner * 3.0) * 0.05);
		c += trim * own.y * exp(-pow((top - 0.10) / 0.06, 2.0)) * 1.1;
		if (own.z > 0.5 && !side) {                                        // a sign the height of some floors, its bars running
			vec2 s = vec2(u / (wide * 0.30), (top - size.y * 0.24) / (size.y * 0.15));
			if (max(abs(s.x), abs(s.y)) < 1.0) {
				vec2 g = floor(vec2(s.x * 5.0, s.y * 14.0 + floor(TIME * 3.0 + own.x * 20.0)));
				float cell = step(0.45, hash(g + own.x * 13.0));
				vec2 x = fract(vec2(s.x * 5.0, s.y * 14.0)) - 0.5;
				c = trim * (0.05 + cell * smoothstep(0.5, 0.3, max(abs(x.x), abs(x.y))) * 0.42);
			}
		}
	}
	vec3 air = rim_light() * mix(0.30, 0.95, deep) * mix(1.0, 0.45, smoothstep(0.0, 26.0 + deep * 60.0, abs(wpos.y)));
	c = mix(c, air, smoothstep(0.0, 1.0, deep) * 0.72 + 0.14 * exp(-abs(wpos.y) * 0.12));
	ALBEDO = OUT(c * bright);
}
