shader_type spatial;
// The mown lawn: a scan at two sizes so it never repeats, greener where it is watered, worn round the course, melting
// into the photographed park further out. Ours (CC BY-SA 4.0).
render_mode diffuse_burley;
#include "res://games/lanternlinks/shaders/links_lawn.gdshaderinc"
varying vec3 w;

void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = w.xz;
	float m;
	float d;
	vec3 c = lawn(p, m, d);
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	ALBEDO = c;
	NORMAL_MAP = mix(texture(t_nrm, p * 0.55).rgb, texture(t_nrm, q * 0.37 + 0.4).rgb, m);
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
	//FADE ALPHA = 1.0 - smoothstep(17.0, 30.0, length(p - (box.xy + box.zw * 0.5)));
}
