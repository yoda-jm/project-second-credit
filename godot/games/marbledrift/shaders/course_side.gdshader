shader_type spatial;
// Marble Drift: the flanks of the course: birch plywood, its plies showing at the cut, under the veneer and a brass strip;
// and the oak blocks' sides. UV = along the edge, height; UV2.x = depth under the top; COLOR.r = 1 on a wall. CC BY-SA 4.0.
render_mode cull_back;
#include "res://games/marbledrift/shaders/drift.gdshaderinc"
uniform sampler2D t_oak : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_iron : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float a = UV.x;
	float d = UV2.x;
	float px = max(fwidth(d), 1e-4);
	vec3 wn = normalize(wnrm);
	vec3 col;
	float rough = 0.38, metal = 0.0;
	float up = 0.0;
	float det = texture(t_detail, vec2(a, d) * 0.4).r;
	if (COLOR.r > 0.5) {
		vec2 q = vec2(d * 0.23, a * 0.23) + hash2(vec2(floor(a), wn.x * 3.0)) * 5.0;
		col = LIN(texture(t_oak, q).rgb) * vec3(0.95, 0.78, 0.6) * mix(0.85, 1.12, hash2(vec2(floor(a), 2.0)).x);
		float e = min(fract(a), 1.0 - fract(a));
		col *= mix(0.25, 1.0, smoothstep(0.0, 0.02, e));
		up = smoothstep(0.06, 0.0, d);
		col *= 1.0 + up * 0.3;
		col *= mix(0.55, 1.0, smoothstep(1.5, 0.9, d));      // the shelter at its foot
	} else {
		// plies of uneven thickness, none quite straight
		float run = a + wn.x * 37.0;
		float wav = (texture(t_detail, vec2(run * 0.021, 0.37)).b - 0.4) * 0.03 + sin(run * 0.31) * 0.006;
		float y = (d - 0.16 + wav) / 0.088;
		float i = floor(y);
		float at = y - i;
		float cut = 0.5 + (hash2(vec2(i, 3.1)).x - 0.5) * 0.45;       // each pair shares its room unevenly
		float odd = step(cut, at);
		float f = odd < 0.5 ? at / cut : (at - cut) / (1.0 - cut);
		float thick = 0.088 * (odd < 0.5 ? cut : 1.0 - cut);
		vec2 h = hash2(vec2(i * 2.0 + odd, floor(wn.x * 2.0 + 5.0)));
		vec3 g = LIN(texture(t_pale, odd < 0.5 ? vec2(run * 0.33 + h.x * 5.0, d * 0.9 + h.y) : vec2(d * 1.1 + h.y, run * 1.9 + h.x)).rgb);
		g = max(vec3(0.76, 0.65, 0.48) + (g - vec3(0.76, 0.65, 0.48)) * 2.4, vec3(0.1));
		col = g * (odd < 0.5 ? vec3(0.90, 0.72, 0.50) : vec3(0.50, 0.33, 0.19)) * mix(0.78, 1.1, h.x);
		// end grain: pores, and hairs torn by the saw
		vec2 pc = vec2(run * 46.0, y * 9.0);
		float pore = hash2(floor(pc)).x;
		col *= 1.0 - odd * step(0.8, pore) * 0.35 * clamp(0.03 / px, 0.0, 1.0);
		col = mix(vec3(0.42, 0.31, 0.19), col, clamp(0.05 / px, 0.0, 1.0));      // too far off to tell the plies apart
		float glue = clamp((0.004 - min(f, 1.0 - f) * thick) / px + 0.5, 0.0, 1.0) * clamp(0.008 / px, 0.0, 1.0);
		col = mix(col, vec3(0.05, 0.025, 0.012), glue * 0.75);
		// a void in a ply here and there
		vec2 vc = vec2(floor(run / 1.7), i);
		vec2 vh = hash2(vc + 11.0);
		float gapw = odd * step(0.985, vh.x) * smoothstep(0.12, 0.05, abs(fract(run / 1.7) - 0.3 - vh.y * 0.4) * 1.7);
		col *= 1.0 - gapw * 0.85;
		rough = 0.5;
		// hand marks and dust
		col *= 0.9 + 0.2 * texture(t_detail, vec2(run, d) * 0.12).b;
		// here and there a knot hole in a ply, filled
		float brass = step(d, 0.13) * step(0.0, d);
		float b = texture(t_iron, vec2(a * 0.12, d)).r;
		if (brass > 0.5) {
			col = vec3(0.62, 0.42, 0.17) * (0.72 + b * 0.65);
			col = mix(col, vec3(0.2, 0.12, 0.05), smoothstep(0.3, 0.8, texture(t_detail, vec2(a, d) * 0.31).b) * 0.5);
			metal = 1.0;
			rough = 0.26 + b * 0.2;
			up = smoothstep(0.05, 0.0, d);
		}
		col *= mix(1.0, 0.4, smoothstep(0.13, 0.15, d) * smoothstep(0.2, 0.15, d));
		col *= mix(1.0, 0.72, smoothstep(0.9, 1.6, d));
		up -= smoothstep(1.52, 1.6, d) * 0.6;
	}
	// where two boards meet at a corner: the joint, and the arris rounded over
	float corner = min(COLOR.g, COLOR.b);
	col *= 1.0 - 0.45 * smoothstep(0.03, 0.0, abs(corner - 0.06)) * step(0.13, d);
	vec3 n = normalize(wn + vec3(0.0, up * 0.8, 0.0));
	ALBEDO = OUT(col);
	METALLIC = metal;
	ROUGHNESS = clamp(rough + det * 0.15, 0.1, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
