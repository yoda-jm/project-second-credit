shader_type spatial;
// Marble Drift: the glass panes of the course, held in brass. What stands far below shows through them, out of focus; the
// thickness of the pane is green at its edges. CC BY-SA 4.0.
render_mode cull_back, depth_draw_always;
#include "res://games/marbledrift/shaders/drift.gdshaderinc"
uniform sampler2D t_screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D t_iron : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 wn = normalize(wnrm);
	vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec2 p = UV;
	vec2 cell = floor(p);
	vec2 f = p - cell;
	vec2 e2 = min(f, 1.0 - f);
	float e = min(e2.x, e2.y);
	float px = max(length(fwidth(p)) * 0.7, 1e-4);
	bool edge_face = COLOR.r > 0.5;
	vec2 h = hash2(cell);
	vec3 det = texture(t_detail, p * 0.27).rgb;
	vec3 fine = texture(t_detail, p * 1.1 + 0.4).rgb;
	vec2 bow = (f - 0.5) * (f - 0.5) * (f - 0.5) * 0.35 + (h - 0.5) * 0.014;
	vec3 tx = normalize(vec3(1.0, 0.0, 0.0) - wn * wn.x);
	vec3 tz = normalize(vec3(0.0, 0.0, 1.0) - wn * wn.z);
	vec3 n = edge_face ? wn : normalize(wn + tx * bow.x + tz * bow.y);
	vec3 behind = LIN(textureLod(t_screen, SCREEN_UV + bow * 0.08 + vec2(0.0, 0.004), 1.6 + det.g).rgb);
	float fres = 0.07 + 0.93 * pow(1.0 - clamp(dot(n, wv), 0.0, 1.0), 5.0);
	float deep = smoothstep(0.16, 0.05, e);
	vec3 tint = mix(vec3(0.9, 0.97, 0.94), vec3(0.3, 0.62, 0.5), deep * 0.75);
	vec2 bl = ball_light(wpos);
	vec3 col = vec3(0.012, 0.022, 0.019) * 0.5 + det.r * 0.02 + smoothstep(0.5, 0.95, det.b) * 0.015;
	vec3 emit = behind * tint * (1.0 - fres) * mix(1.0, bl.x, 0.4);
	emit += LIN(glass_col) * sun_col * bl.y * 0.1;
	// the pane's own edge, lit from inside, along the bars
	emit += vec3(0.02, 0.11, 0.08) * amb_col * smoothstep(0.09, 0.045, e);
	float metal = 0.0;
	float rough = 0.07 + det.g * 0.12 + fine.r * 0.05;
	if (edge_face) {
		emit = behind * vec3(0.12, 0.42, 0.32) + vec3(0.01, 0.05, 0.038) * amb_col;
		rough = 0.12;
	}
	float bar = edge_face ? 0.0 : clamp((0.045 - e) / px + 0.5, 0.0, 1.0);
	if (bar > 0.001) {
		float along = e2.x < e2.y ? p.y : p.x;
		float b = texture(t_iron, vec2(along * 0.12, e * 2.0)).r;
		col = mix(col, vec3(0.62, 0.42, 0.17) * (0.72 + b * 0.65) * bl.x, bar);
		metal = bar;
		rough = mix(rough, 0.34 + b * 0.2, bar);
		emit *= 1.0 - bar;
		vec2 away = e2.x < e2.y ? vec2(f.x < 0.5 ? 1.0 : -1.0, 0.0) : vec2(0.0, f.y < 0.5 ? 1.0 : -1.0);
		n = normalize(n + (tx * away.x + tz * away.y) * bar * (0.5 - e / 0.045) * 0.5);
	}
	vec4 bm = ball_mirror(wpos, reflect(-wv, n));
	emit += bm.rgb * bm.a * mix(fres, 0.6, metal);
	ALBEDO = OUT(col);
	EMISSION = OUT(emit);
	METALLIC = metal;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	SPECULAR = 0.55 * (1.0 - bm.a * 0.85);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
