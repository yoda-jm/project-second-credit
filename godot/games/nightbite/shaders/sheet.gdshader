shader_type spatial;
// Nightbite: the sign's sheet: enamelled steel, painted by hand under the tubes (the bodies of the letters, so to speak, are
// the walls of the maze), scratched, rusting at its screws, and lit by what is mounted on it. CC BY-SA 4.0.
render_mode cull_back;
#include "res://games/nightbite/shaders/night.gdshaderinc"
uniform sampler2D t_sheet : filter_linear_mipmap_anisotropic, repeat_enable;      // R paint, G rust, B rust's own red
uniform sampler2D t_sheet_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_sdf : filter_linear, repeat_disable;                          // distance to the middle of the walls
uniform vec2 board = vec2(21.0);
uniform vec3 paint = vec3(0.02, 0.02, 0.05);
uniform vec3 fill = vec3(0.2, 0.1, 0.4);
uniform float margin = 0.7;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = wpos.xz;
	vec3 wn = normalize(wnrm);
	bool face = wn.y > 0.6;
	vec2 uv = p * 0.06;
	vec4 s = texture(t_sheet, uv + 0.13);
	vec3 det = texture(t_detail, p * 0.09).rgb;
	vec3 fine = texture(t_detail, p.yx * 0.31 + 0.3).rgb;
	float px = length(fwidth(p)) * 0.7;
	float sd = texture(t_sdf, (p + 1.0) / (board + 2.0)).r;
	float body = face ? smoothstep(px + 0.006, -px - 0.006, sd - 0.17 + (fine.b - 0.5) * 0.03 + (det.g - 0.5) * 0.04) : 0.0;
	float wear = smoothstep(0.62, 0.8, det.b * 0.6 + fine.b * 0.35 + det.r * 0.5);
	vec3 col = mix(paint, fill, 0.35 + 0.12 * body * (1.0 - wear * 0.8));
	col *= 0.2 + 1.4 * s.r;
	// rust: from the scan, and running down from the screws and the edge
	vec2 half_b = board * 0.5 + margin;
	vec2 q = abs(p - board * 0.5);
	float edge = min(half_b.x - q.x, half_b.y - q.y);
	float rust = clamp(s.g * 1.4 - 0.25, 0.0, 1.0) + smoothstep(0.35, 0.0, edge - det.b * 0.4 + 0.12) * smoothstep(0.35, 0.6, fine.b) * 0.8;
	rust = clamp(rust, 0.0, 1.0);
	col = mix(col, vec3(0.12, 0.045, 0.015) * (0.4 + 1.2 * fine.b), rust);
	// two seams, where three sheets meet
	float seam = abs(abs(p.x - board.x * 0.5) - board.x / 6.0);
	float gap = smoothstep(px + 0.012, 0.0, seam) * float(face);
	col *= 1.0 - gap * 0.9;
	vec3 tn = texture(t_sheet_nrm, uv + 0.13).rgb * 2.0 - 1.0;
	vec3 n = wn;
	// up close: orange peel, hair scratches, dust
	float close = smoothstep(0.03, 0.006, px);
	vec3 peel = texture(t_detail, p * 1.9).rgb;
	vec3 peel2 = texture(t_detail, p.yx * 1.9 + vec2(0.014, 0.0)).rgb;
	vec3 hair = texture(t_detail, vec2(p.x * 0.35 + p.y * 0.12, p.y * 4.0)).rgb;
	float scratch = smoothstep(0.7, 0.86, hair.b) * close;
	float dust = smoothstep(0.45, 0.75, peel.b * 0.6 + fine.b * 0.5) * close;
	col = mix(col, vec3(0.16, 0.15, 0.14), dust * 0.10 + scratch * 0.14);
	if (face) {
		n = normalize(vec3(tn.x * 0.07 + (fine.r - 0.5) * 0.02 + (peel.b - 0.5) * 0.16 * close, 1.0, -tn.y * 0.07 + (det.b - 0.5) * 0.03 + (peel2.b - 0.5) * 0.16 * close));
		n = normalize(n + vec3(sin(p.x * 0.9 + p.y * 0.23), 0.0, sin(p.y * 0.7)) * 0.012);      // sheet steel is never flat
	}
	float rough = mix(0.22 + det.g * 0.2 + det.r * 0.15, 0.85, rust) + dust * 0.25 + scratch * 0.2;
	vec3 light = neon * neon_on * tubes_on(p, n, 0.25, 0) * 0.8;
	light += bulbs_on(wpos, n) * 0.34;
	light += movers_on(wpos, n) * 0.95;
	float shade = 1.0;                                    // a body over the sheet keeps the tubes' light off it
	for (int i = 0; i < 6; i++) {
		vec2 o = p - movers[i].xz - vec2(0.0, 0.05);
		if (movers[i].w > 0.0) { shade *= 1.0 - 0.6 * exp(-dot(o, o) * 7.0); }
	}
	light *= shade;
	vec2 cell = fract(p) - 0.5;
	light *= 1.0 - 0.75 * exp(-dot(cell, cell) * 20.0) * step(0.01, bulb_at(ivec2(floor(p))) + 0.02) * float(face) * step(0.45, sd);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 r = reflect(v, normalize(mix(wn, n, face ? 0.3 : 1.0)));          // enamel: the clear coat is smoother than what is under it
	float f = 0.045 + 0.955 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 5.0);
	f *= 1.0 - rust;
	vec3 spec = lights_in(wpos, r, 0.6 + rough * 4.0) * 4.0 + min(env(r, 7.5), vec3(0.6)) * 0.5;
	ALBEDO = OUT(col);
	ROUGHNESS = clamp(rough + 0.25, 0.45, 1.0);
	SPECULAR = 0.03;
	EMISSION = OUT(col * light + spec * f);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = face ? 0.8 : 0.6;
}
