shader_type spatial;
// Inkstorm: the ink that lies over the map: deep blue-black, wet, stirred about the storm. The chart's lines can just be made out
// under it. CC BY-SA 4.0.
#include "res://games/inkstorm/shaders/map.gdshaderinc"
uniform float now = 0.0;
uniform float lift = 1.0;
uniform vec4 storms[2];                                                  // x, z, how strong
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 w = wpos.xz;
	vec2 a = texture(t_detail, w * 0.10 + vec2(now * 0.006, -now * 0.004)).rb;
	vec2 b = texture(t_detail, w.yx * 0.23 - vec2(now * 0.005, now * 0.007)).br;
	vec2 n = (a + b - 1.0) * 0.045;
	for (int i = 0; i < 2; i++) {
		if (storms[i].z > 0.0) {
			vec2 q = w - storms[i].xy;
			float r = length(q);
			n += q / max(r, 0.05) * sin(r * 16.0 - now * 9.0) * exp(-r * 1.1) * 0.11 * storms[i].z;
		}
	}
	vec3 s = slope(w);
	vec2 e = engraved(w, s);
	float thin = texture(t_detail, w * 0.06 + 0.4).b * 0.6 + texture(t_detail, w * 0.17).b * 0.4;
	vec3 col = mix(vec3(0.0045, 0.0055, 0.011), vec3(0.016, 0.015, 0.020), smoothstep(0.35, 0.75, thin));
	col += vec3(0.055, 0.042, 0.026) * max(e.x, e.y) * (0.25 + 0.5 * thin);
	ALBEDO = col * lift;
	ROUGHNESS = 0.22 + 0.16 * thin;
	SPECULAR = 0.16;                                                     // little of the room shows in it: the game must stand out
	NORMAL = normalize((VIEW_MATRIX * vec4(n.x, 1.0, n.y, 0.0)).xyz);
}
