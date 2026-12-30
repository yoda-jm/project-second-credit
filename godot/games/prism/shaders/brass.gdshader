shader_type spatial;
// Prism Breaker: the tray's brass lining, drawn lengthwise: it holds a long, streaked reflection of the stone, the bricks and
// the ball in front of it. CC BY-SA 4.0.
render_mode ambient_light_disabled;
#include "res://games/prism/shaders/bench.gdshaderinc"
varying vec3 wpos;
varying vec3 wnrm;
varying vec3 v_sun;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(wnrm);
	vec3 along = abs(n.x) > 0.6 ? vec3(0.0, 0.0, 1.0) : abs(n.z) > 0.6 ? vec3(1.0, 0.0, 0.0) : abs(wpos.x) > 6.4 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 across = cross(n, along);
	vec2 q = vec2(dot(wpos, along), dot(wpos, across));
	float fine = texture(t_detail, q * vec2(0.05, 2.6)).r - 0.5;            // the drawing's lines
	float wide = texture(t_detail, q * vec2(0.03, 0.7) + 0.3).b - 0.5;
	float stain = texture(t_detail, q * 0.16 + 0.1).b;
	vec3 metal = mix(vec3(0.52, 0.335, 0.115), vec3(0.30, 0.18, 0.07), smoothstep(0.5, 0.9, stain) * 0.6);
	metal *= 1.0 + fine * 0.5 + wide * 0.35;
	float joint = smoothstep(0.0, 0.09, wpos.y);                            // old polish in the corner
	metal *= mix(0.25, 1.0, joint);
	vec3 o = wpos + n * 0.004;
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		float k = (float(i) - 1.5) * 0.11 + fine * 0.22;
		vec3 m = normalize(n + across * (k + wide * 0.05) + along * fine * 0.02);
		vec3 r = reflect(v, m);
		if (dot(r, n) < 0.02) { r = normalize(r - n * (dot(r, n) - 0.03)); }
		sum += trace(o, r, 2.5, 8);
	}
	v_sun = through(o);
	EMISSION = OUT(metal * sum * 0.25);
	ALBEDO = OUT(metal * 0.12);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + across * fine * 0.25), 0.0)).xyz);
}
void light() {
	float l = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	vec3 c = LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? v_sun : vec3(1.0));
	DIFFUSE_LIGHT += l * c;
	SPECULAR_LIGHT += l * c * vec3(0.8, 0.57, 0.27) * pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 60.0) * 3.0;
}
