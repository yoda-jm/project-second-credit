shader_type spatial;
// Marble Drift: the top of the course, as a cabinet maker would lay it. Squares of two veneers under lacquer, each cut from
// its own place in the sheet and lying a hair out of level with its neighbours, so the light breaks from one to the next;
// brass at the edges over the drop; cork where the floor holds, a small ebony and maple chequer at the goal, a brass tray of
// green acid, oak blocks for walls. UV = world x, z; the kinds come from the map (drift.gdshaderinc). CC BY-SA 4.0.
render_mode cull_back;
#include "res://games/marbledrift/shaders/drift.gdshaderinc"

uniform sampler2D t_cork : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_cork_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_oak : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_pale_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_iron : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float line(float d, float w, float px) {        // a line of half width w at distance d, never thinner than a pixel
	return clamp((w - d) / px + 0.5, 0.0, 1.0) * clamp(2.0 * w / px, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV;
	vec2 cell = floor(p);
	ivec2 ic = ivec2(cell);
	int k = kind_at(ic);
	if (k == VOID || k == 5) { discard; }
	vec2 f = p - cell;
	float px = max(length(fwidth(p)) * 0.7, 1e-4);
	float par = mod(cell.x + cell.y, 2.0);
	vec2 h = hash2(cell);
	vec3 wn = normalize(wnrm);
	vec3 tx = normalize(vec3(1.0, 0.0, 0.0) - wn * wn.x);
	vec3 tz = normalize(vec3(0.0, 0.0, 1.0) - wn * wn.z);
	vec4 near = vec4(f.x, 1.0 - f.x, f.y, 1.0 - f.y);                // to the cell's four edges
	int ks[4] = {kind_at(ic + ivec2(-1, 0)), kind_at(ic + ivec2(1, 0)), kind_at(ic + ivec2(0, -1)), kind_at(ic + ivec2(0, 1))};
	float rim = 9.0;               // distance to the drop
	float wall = 9.0;              // to the foot of a wall
	float other = 9.0;             // to another kind of floor
	vec2 slope = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 dir = i < 2 ? vec2(i == 0 ? -1.0 : 1.0, 0.0) : vec2(0.0, i == 2 ? -1.0 : 1.0);
		if (ks[i] == VOID || ks[i] == 5 || (k == 1 && ks[i] != 1)) { if (near[i] < rim) { rim = near[i]; slope = dir; } }
		else if (ks[i] == 1 && k != 1) { wall = min(wall, near[i]); }
		if (ks[i] != k && ks[i] != VOID) { other = min(other, near[i]); }
	}
	// an inner corner: only the diagonal neighbour is missing
	for (int i = 0; i < 4; i++) {
		vec2 s = vec2(i % 2 == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0);
		if (kind_at(ic + ivec2(s)) == VOID && kind_at(ic + ivec2(int(s.x), 0)) != VOID && kind_at(ic + ivec2(0, int(s.y))) != VOID && k != 1) {
			vec2 q = vec2(s.x < 0.0 ? f.x : 1.0 - f.x, s.y < 0.0 ? f.y : 1.0 - f.y);
			float m = max(q.x, q.y);
			if (m < rim) { rim = m; slope = q.x > q.y ? vec2(s.x, 0.0) : vec2(0.0, s.y); }
		}
	}
	vec3 det = texture(t_detail, p * 0.31).rgb;
	vec3 fine = texture(t_detail, p.yx * 0.83 + 0.37).rgb;
	vec3 col;
	float rough = 0.2;
	float metal = 0.0;
	float coat = 1.0;
	vec2 tilt = (h - 0.5) * 0.022;                         // no tile lies quite level
	vec3 emit = vec3(0.0);
	float joint = min(min(near.x, near.y), min(near.z, near.w));
	float gap = line(joint, 0.004 + 0.006 * texture(t_detail, p * 0.11).b, px);

	if (k == 0 || k == 4) {
		if (k == 4) {
			vec2 q = p * 4.0;
			vec2 qc = floor(q);
			par = mod(qc.x + qc.y, 2.0);
			col = veneer(p * 1.0, qc, par);
			col = par < 0.5 ? col * 1.05 : col * vec3(0.16, 0.13, 0.12);
			vec2 e = min(q - qc, 1.0 - (q - qc));
			gap = line(min(e.x, e.y) * 0.25, 0.004, px) * 0.8;
			tilt = (hash2(qc) - 0.5) * 0.014;
		} else {
			// on a slope the squares are cut along the slope: more of them, not longer ones
			vec3 g = normalize(cross(dFdx(wpos), dFdy(wpos)));
			float steep = 1.0 / max(abs(g.y), 0.1);
			if (steep > 1.45) {
				float n = floor(steep + 0.5);
				bool ax = abs(g.x) > abs(g.z);
				float u = ax ? p.x : p.y;
				float row = floor(u * n);
				float side = ax ? cell.y : cell.x;
				par = mod(row + side, 2.0);
				vec2 pc = ax ? vec2(row, side + 50.0) : vec2(side + 50.0, row);
				h = hash2(pc);
				tilt = (h - 0.5) * 0.022;
				vec2 sp = ax ? vec2(p.x * steep, p.y) : vec2(p.x, p.y * steep);
				col = veneer(sp, pc, par);
				float fu = fract(u * n);
				gap = max(gap, line(min(fu, 1.0 - fu) * steep / n, 0.006, px * steep));
			} else {
				col = veneer(p, cell, par);
			}
		}
		vec3 n = texture(t_pale_nrm, (par < 0.5 ? p.yx : p) * 0.23 + h * 7.0).rgb * 2.0 - 1.0;
		tilt += n.xy * 0.03;
		rough = 0.26 + 0.1 * fine.b + 0.12 * h.x;
		// rubbed and dusty in places, where it has been played on
		float worn = smoothstep(0.35, 0.75, texture(t_detail, p * 0.043 + 0.2).b);
		rough += worn * 0.16;
		col = mix(col, vec3(dot(col, vec3(0.33))) * 1.05 + 0.012, worn * 0.12);
		// worn along the middle of the way, where everything rolls: the lacquer is duller there
		col = mix(col, vec3(0.018, 0.01, 0.006), gap * 0.85);
	} else if (k == 6) {
		vec2 q = p * 0.33;
		float other_cut = smoothstep(0.45, 0.55, texture(t_detail, p * 0.09).b);      // two cuts of it, so that it does not repeat
		col = LIN(mix(texture(t_cork, q).rgb, texture(t_cork, q.yx * 0.83 + 0.37).rgb, other_cut));
		col.g = min(col.g, col.r * 0.82);
		col = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), col, 0.75);
		col = max(vec3(0.36, 0.21, 0.09) + (col - vec3(0.36, 0.21, 0.09)) * 1.05, vec3(0.02)) * vec3(0.62, 0.62, 0.5);
		col *= 0.75 + 0.5 * texture(t_cork, p * 0.021).g;
		vec3 n = texture(t_cork_nrm, q).rgb * 2.0 - 1.0;
		tilt = n.xy * 0.9;
		rough = 0.8;
		coat = 0.0;
		gap = 0.0;
	} else if (k == 1) {
		vec2 q = p * vec2(0.23, 0.23) + hash2(vec2(cell.x + cell.y * 0.0, 5.0)) * 3.0;
		col = LIN(texture(t_oak, q.yx).rgb) * vec3(0.95, 0.78, 0.6) * mix(0.85, 1.12, h.x);
		rough = 0.34;
		coat = 0.5;
		float bev = smoothstep(0.075, 0.0, rim);
		tilt += slope * bev * bev * 0.9;
		col *= 1.0 + bev * 0.35;
		rim = 9.0;
		col = mix(col, vec3(0.02, 0.012, 0.007), gap * 0.9 * step(0.02, 9.0));
	} else {
		// the acid: a thin green liquid moving in its tray
		vec3 ray = normalize(wpos - CAMERA_POSITION_WORLD);
		float sink = 0.07;                                     // the liquid stands below the rim
		vec2 lp = p + ray.xz / max(-ray.y, 0.15) * sink;
		float in_wall = kind_at(ivec2(floor(lp))) == 3 ? 0.0 : 1.0;
		vec2 lf = fract(lp);
		float edge = 9.0;
		ivec2 li = ivec2(floor(lp));
		if (kind_at(li + ivec2(-1, 0)) != 3) { edge = min(edge, lf.x); }
		if (kind_at(li + ivec2(1, 0)) != 3) { edge = min(edge, 1.0 - lf.x); }
		if (kind_at(li + ivec2(0, -1)) != 3) { edge = min(edge, lf.y); }
		if (kind_at(li + ivec2(0, 1)) != 3) { edge = min(edge, 1.0 - lf.y); }
		p = lp;
		vec2 q = p * 1.7;
		float t = TIME * 0.55;
		vec2 g = vec2(0.0);
		for (int i = 0; i < 5; i++) {
			float a = float(i) * 2.4 + 0.5;
			vec2 d = vec2(cos(a), sin(a));
			float fr = 1.6 + float(i) * 1.15;
			g += d * cos(dot(q, d) * fr + t * (1.0 + float(i) * 0.33) + float(i)) * 0.5 / fr * fr * 0.16;
		}
		tilt = g * 0.55;
		vec2 bed = p + g * 0.12;
		float dots = texture(t_iron, bed * 0.33).r;
		float caus = pow(clamp(0.5 + 0.5 * sin(bed.x * 7.0 + g.x * 9.0 + t) * sin(bed.y * 7.0 + g.y * 9.0 - t * 0.8), 0.0, 1.0), 5.0);
		col = vec3(0.02, 0.10, 0.006) * (0.3 + dots * 1.6);
		emit = vec3(0.045, 0.22, 0.01) * (0.1 + caus * 0.55) * (0.4 + dots);
		vec2 bc = floor(p * 3.0 + vec2(0.0, 0.0));
		vec2 bh = hash2(bc + floor(TIME * 0.4 + hash2(bc).x) * 7.0);
		float age = fract(TIME * 0.4 + hash2(bc).x);
		float bd = length(fract(p * 3.0) - 0.3 - bh * 0.4) - 0.2 * age * bh.x;
		float bub = smoothstep(0.03, 0.0, abs(bd)) * step(age, 0.94) * step(0.5, bh.y);
		emit += vec3(0.2, 0.5, 0.1) * bub * 0.35;
		float men = smoothstep(0.05, 0.0, edge);
		tilt += (f - 0.5) * men * 0.8;
		col = mix(col, vec3(0.012, 0.05, 0.004), men * 0.6) * (0.55 + 0.45 * smoothstep(0.0, 0.5, edge));
		emit = emit * smoothstep(0.0, 0.3, edge) + vec3(0.2, 0.32, 0.12) * line(abs(edge - 0.018), 0.008, px) * (amb_col.g + 0.3) * 0.6;
		rough = 0.05;
		if (in_wall > 0.5) {
			col = vec3(0.16, 0.10, 0.035);
			emit = vec3(0.0);
			rough = 0.4;
			tilt = vec2(0.0);
		}
		p = UV;
		gap = 0.0;
	}
	// strips of brass, pinned every so often: over the drop, and between one floor and another
	float strip = k == 1 ? 0.0 : max(line(abs(rim - 0.045), 0.045, px), line(other, k == 3 ? 0.07 : 0.028, px));
	if (strip > 0.001) {
		float along = abs(slope.x) > 0.5 ? p.y : p.x;
		float b = texture(t_iron, vec2(along * 0.12, rim * 2.0) + 0.2).r;
		vec3 brass = vec3(0.62, 0.42, 0.17) * (0.72 + b * 0.65);
		brass = mix(brass, vec3(0.2, 0.12, 0.05), smoothstep(0.45, 0.8, det.b) * 0.45);
		col = mix(col, brass, strip);
		metal = strip;
		rough = mix(rough, 0.32 + b * 0.2 + fine.r * 0.15, strip);
		if (rim < 0.1) {
			float pin = length(vec2((fract(along / 2.0 + 0.25) - 0.5) * 2.0, rim - 0.045));
			col *= 1.0 - 0.75 * line(abs(pin - 0.026), 0.005, px);
			float butt = abs(fract(along / 6.0 + 0.1) - 0.5) * 6.0;
			col *= 1.0 - 0.8 * line(butt, 0.006, px);
		}
		coat *= 1.0 - strip;
		emit *= 1.0 - strip;
		tilt = mix(tilt, slope * smoothstep(0.05, 0.0, rim) * 0.8 + (fine.xy - 0.4) * 0.03, strip);
		col = mix(col, vec3(0.02, 0.012, 0.006), line(abs(rim - 0.094), 0.005, px) * 0.8);
	}
	// handling: fine scratches, and what fingers leave
	rough += det.g * 0.09 + det.r * 0.12;
	col *= 1.0 + det.r * 0.05;
	// shelter at the foot of the walls
	float shade = 1.0 - 0.5 * exp(-wall * 5.0);
	vec2 bl = ball_light(wpos);
	col *= shade * bl.x;
	emit += (metal > 0.5 ? vec3(0.4, 0.3, 0.16) : min(col / max(bl.x, 0.2) * 0.95 + 0.006, vec3(1.0))) * mix(vec3(1.0), LIN(glass_col), 0.5) * sun_col * bl.y * 0.75;
	vec3 n = normalize(wn + tx * tilt.x + tz * tilt.y);
	// the marbles stand mirrored in the lacquer
	vec3 wv = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-wv, n);
	vec4 bm = ball_mirror(wpos, r);
	float fres = 0.04 + 0.96 * pow(1.0 - clamp(dot(n, wv), 0.0, 1.0), 5.0);
	float shine = mix(fres * coat, 0.6, metal) * (k == 6 ? 0.0 : 1.0);
	emit += bm.rgb * bm.a * shine * 0.9;

	ALBEDO = OUT(col);
	METALLIC = metal;
	ROUGHNESS = clamp(rough, 0.06, 1.0);
	SPECULAR = mix(k == 3 ? 0.5 : 0.15, 0.5, metal) * (1.0 - bm.a * 0.85);
	EMISSION = OUT(emit);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = shade * mix(1.0, bl.x, 0.6);
}
