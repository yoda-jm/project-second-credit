shader_type spatial;
// Nightbite: the brick wall the sign hangs on, damp from the evening's rain, taking the colour of the neon. CC BY-SA 4.0.
render_mode cull_back;
#include "res://games/nightbite/shaders/night.gdshaderinc"
uniform sampler2D t_brick : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_brick_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_brick_rgh : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 board = vec2(21.0);
uniform float margin = 0.7;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz;
	vec2 uv = p * 0.06;
	float big = texture(t_detail, p * 0.011).b;
	float mid = texture(t_detail, p * 0.047 + 0.4).b;
	vec3 a = LIN(texture(t_brick, uv).rgb);
	vec3 b = LIN(texture(t_brick, uv + vec2(0.5, 0.0)).rgb);          // half a sheet across: the courses still meet
	float pick = step(0.5, fract(floor(p.y * 0.06 * 14.0) * 0.37 + big * 2.0));
	vec3 col = mix(a, b, pick);
	vec3 tn = mix(texture(t_brick_nrm, uv).rgb, texture(t_brick_nrm, uv + vec2(0.5, 0.0)).rgb, pick) * 2.0 - 1.0;
	float rgh = texture(t_brick_rgh, uv).r;
	col = mix(vec3(dot(col, vec3(0.35, 0.5, 0.15))), col, 0.72) * (0.4 + 0.75 * big);
	// damp: darker and shinier, in runs down the wall
	float run = texture(t_detail, vec2(p.x * 0.06, p.y * 0.006) + 0.17).b;
	float wet = smoothstep(0.38, 0.7, run * 0.7 + mid * 0.5);
	col *= 1.0 - 0.45 * wet;
	// soot and rust under the sign
	vec2 q = p - board * 0.5;
	float under = smoothstep(4.0, 0.0, q.y - board.y * 0.5) * step(board.y * 0.5, q.y) * smoothstep(board.x * 0.5 + margin, board.x * 0.5, abs(q.x));
	col = mix(col, col * vec3(0.55, 0.42, 0.34), under * smoothstep(0.35, 0.65, texture(t_detail, vec2(p.x * 0.21, p.y * 0.012)).b));
	vec3 n = normalize(vec3(tn.x * 0.4, 1.0, -tn.y * 0.4));
	// the sheet stands off the wall and keeps its light from what is right behind it
	vec2 o = max(abs(q) - board * 0.5 - margin, 0.0);
	float away = length(o);
	float seen = smoothstep(0.1, 3.0, away) * 0.97 + 0.03;
	vec3 light = neon * neon_on * tubes_on(p, n, 1.2, 1) * seen * 5.0;
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 r = reflect(v, n);
	float rough = mix(0.8, 0.38, wet) * (0.7 + 0.4 * rgh);
	float f = 0.03 + 0.5 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 5.0);
	// the shine of the tubes on damp brick, drawn out towards them
	vec2 to = -normalize(q + 1e-4);
	float glint = pow(clamp(dot(normalize(vec3(to.x, 0.35, to.y) - v), n), 0.0, 1.0), mix(6.0, 18.0, wet));
	vec3 spec = neon * neon_on * light_map(p).g * seen * glint * (0.08 + wet * 0.5) + min(env(r, 7.5), vec3(0.6)) * f * (0.2 + 0.6 * wet);
	ALBEDO = OUT(col);
	ROUGHNESS = clamp(rough + 0.2, 0.6, 1.0);
	SPECULAR = 0.04 + 0.12 * wet;
	EMISSION = OUT(col * light + spec);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = mix(0.25, 1.0, smoothstep(0.0, 1.6, away));
	AO_LIGHT_AFFECT = 0.7;
}
