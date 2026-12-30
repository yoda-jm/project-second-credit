shader_type spatial;
// Nova Wardens: machined metal, brushed and worn, all its mirroring worked out here so that it looks the same whatever the
// renderer. INSTANCE_CUSTOM (many = 1): what glows of it (rgb), how hot it is (a). CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/novawardens/shaders/nova.gdshaderinc"
uniform vec3 metal = vec3(0.10, 0.115, 0.15);
uniform float rough = 0.35;
uniform float many = 0.0;
uniform float grain = 1.0;
uniform float stands = 0.0;                                       // 1: in the water: neither it nor its image crosses the surface
uniform float haze = 0.0;                                         // how far it stands in the night air
varying vec3 wpos;
varying vec3 wnrm;
varying vec3 lpos;
varying flat vec4 own;
varying flat float up;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = MODEL_NORMAL_MATRIX * NORMAL;
	lpos = VERTEX;
	up = sign(determinant(mat3(MODEL_MATRIX)));
	own = many > 0.5 ? INSTANCE_CUSTOM : vec4(0.0);
}
void fragment() {
	if (stands > 0.5 && wpos.y * up < 0.0) { discard; }
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(wnrm);
	vec3 a = cross(dFdx(lpos), dFdy(lpos));
	a = abs(a) / max(length(a), 1e-12);
	vec2 q = (a.z > 0.6 ? lpos.xy : a.x > 0.6 ? lpos.zy : lpos.xz) * grain;
	float brush = texture(t_detail, q * vec2(0.45, 6.0)).r - 0.5;
	float wear = texture(t_detail, q * 0.9 + 0.2).b;
	n = normalize(n + vec3(0.0, brush, brush) * 0.12 * rough);
	vec3 r = reflect(v, n);
	float c = 1.0 - clamp(-dot(v, n), 0.0, 1.0);
	vec3 base = mix(metal, own.rgb * (0.16 + metal.g * 1.25), many * mix(0.72, 0.42, close) * step(0.001, own.r + own.g));
	vec3 f = base * (0.80 + 0.45 * wear + brush * 0.3) + (vec3(0.5) - base * 0.5) * pow(c, 5.0);
	vec3 col = f * (env(r, 1.0 + rough * 1.6) * 1.9 + env(n, 3.0) * 0.30 + 0.03);
	col += lamplight(wpos, n, v, f, rough);
	col += own.rgb * (0.07 + 0.85 * pow(c, 2.0)) * many * mix(1.0, 0.55, close);          // its own heart lights it, most along its edges
	col += mix(own.rgb, vec3(1.0, 0.42, 0.10), 0.45) * own.a * mix(1.0, 0.45, close) * (0.25 + 1.3 * pow(c, 1.5) + wear * 0.7);
	col = mix(col, rim_light() * 0.42, haze);
	ALBEDO = OUT(col);
}
