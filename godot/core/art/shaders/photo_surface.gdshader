shader_type spatial;
// A photographed surface: a tiling CC0 scan (colour, normal, roughness) laid over any model, then aged by the model's own
// baked mask (tools/blender/photoreal.py: R occlusion, G convex edges, B cavities). Handling rubs the edges bright,
// grime settles in the corners, and scratches and finger marks break up the shine. Mapped triplanar in object space, or
// by UV2 where the model carries its own mapping (boards, dials, sheets). Our own shader (CC BY-SA 4.0).

uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rgh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_mask : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_detail : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;  // R scratches G fingers B smears
uniform sampler2D t_chip : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D t_marks : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;  // R stains G cuts B dust
uniform bool has_marks = false;
uniform vec4 marks_box = vec4(0.0, 0.0, 1.0, 1.0);  // x, z, width, depth in object space
uniform vec3 marks_pale : source_color = vec3(0.34, 0.25, 0.17);
uniform bool by_uv2 = false;
uniform bool world = false;         // map by world position: neighbouring tiles carry one unbroken surface
uniform bool level = false;         // a level ground: mapped from above only (a third of the texture reads)
uniform float damp = 0.0;           // broad wet patches: darker and shinier (ground)
uniform bool has_mask = false;
uniform bool has_chip = false;
uniform float chip_flat = 0.6;          // how readily paint flakes off away from the edges
uniform bool has_scan = true;
uniform float scale = 1.0;          // tiles per metre (triplanar)
uniform vec3 tint : source_color = vec3(1.0);
uniform float saturation = 1.0;
uniform float contrast = 1.0;       // of the scan's colour about its mean
uniform vec3 mean : source_color = vec3(0.5);
uniform float metallic : hint_range(0, 1) = 0.0;
uniform float specular = 0.5;
uniform float rough_lo = 0.1;       // the scan's roughness (0..1) is spread over lo..hi
uniform float rough_hi = 0.6;
uniform float bump = 1.0;
uniform vec3 edge_col : source_color = vec3(0.9, 0.75, 0.45);
uniform float edge_metal = 1.0;
uniform float edge_rough = 0.18;
uniform float edge = 0.5;
uniform vec3 dirt_col : source_color = vec3(0.05, 0.035, 0.02);
uniform float dirt = 0.7;
uniform float tarnish = 0.0;        // broad blotches of oxide on metal
uniform vec3 tarnish_col : source_color = vec3(0.32, 0.2, 0.1);
uniform float scratches = 0.0;
uniform float fingers = 0.0;
uniform float coat = 0.0;           // lacquer or enamel
uniform float coat_rough = 0.08;
uniform float detail_scale = 0.9;
uniform float contact = 0.0;         // how much the occlusion darkens the colour itself: where things stand on this
uniform float stain = 0.0;           // water streaks and damp running down walls, laid out in the world
uniform float run_lo = 0.5;         // where the streaks begin: about the middle of the scan's roughness
uniform float run_soft = 0.13;
uniform vec3 stain_col : source_color = vec3(0.32, 0.36, 0.26);
uniform float soot = 0.0;            // undersides: smoke and shade gather there
uniform bool relief = false;         // a flat grid facing +Z becomes the scan's own relief: mapped by the world, pushed in the depth
uniform sampler2D t_height : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float relief_deep = 0.2;
instance uniform vec2 shift = vec2(0.0);  // which part of the scan this stretch of wall shows
instance uniform float tone = 1.0;  // this piece lighter or darker than its neighbours
instance uniform float seed = 0.0;  // moves the scan, so twin pieces differ
uniform bool by_place = false;       // seed and tone from where the piece stands (photo.gd: `many`)

varying flat float v_seed;
varying flat float v_tone;
varying vec3 opos;
varying vec3 onrm;
varying vec3 wpos;

void vertex() {
	v_seed = seed;
	v_tone = tone;
	if (by_place) {
		v_seed = fract(sin(dot(MODEL_MATRIX[3].xyz, vec3(12.99, 78.23, 37.72))) * 4375.85) * 9.0;
		v_tone = 0.72 + 0.4 * fract(v_seed * 3.1);
	}
	if (relief) {
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		UV2 = vec2(w.x, -w.y) * scale + (by_place ? vec2(fract(v_seed * 0.77), fract(v_seed * 1.31)) : shift);
		float e = 0.012;
		float h = textureLod(t_height, UV2, 0.0).r;
		float hx = textureLod(t_height, UV2 + vec2(e, 0.0), 0.0).r - textureLod(t_height, UV2 - vec2(e, 0.0), 0.0).r;
		float hy = textureLod(t_height, UV2 + vec2(0.0, e), 0.0).r - textureLod(t_height, UV2 - vec2(0.0, e), 0.0).r;
		VERTEX.z -= (1.0 - h) * relief_deep;
		NORMAL = normalize(vec3(-hx, hy, 2.0 * e / scale / relief_deep * 1.6));
	}
	opos = world ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	onrm = world ? MODEL_NORMAL_MATRIX * NORMAL : NORMAL;
}

vec3 unpack(vec3 t) {
	vec3 n = t * 2.0 - 1.0;
	n.xy *= bump;
	return n;
}

void fragment() {
	vec3 base;
	float rgh;
	vec3 det;
	float chip = 0.0;
	vec3 on = normalize(onrm);
	vec3 n_view = NORMAL;
	vec3 p = opos + vec3(v_seed * 3.17, v_seed * 1.73, v_seed * 2.39);
	if (by_uv2) {
		base = has_scan ? texture(t_col, UV2).rgb : vec3(1.0);
		rgh = texture(t_rgh, UV2).r;
		det = texture(t_detail, UV2 * 2.7).rgb;
		if (has_chip) { chip = texture(t_chip, UV2).r; }
		vec3 t = unpack(texture(t_nrm, UV2).rgb);
		// the frame of UV2, from derivatives
		vec3 dpx = dFdx(VERTEX), dpy = dFdy(VERTEX);
		vec2 dux = dFdx(UV2), duy = dFdy(UV2);
		vec3 px = cross(dpy, NORMAL), py = cross(NORMAL, dpx);
		vec3 T = px * dux.x + py * duy.x;
		vec3 B = px * dux.y + py * duy.y;
		float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
		float side = sign(dot(cross(dpx, dpy), NORMAL));  // the screen's y runs up or down with the renderer
		n_view = normalize((T * t.x - B * t.y) * inv * side + NORMAL * max(t.z, 0.2));
	} else if (level) {
		vec2 u = p.xz * scale;
		base = texture(t_col, u).rgb;
		rgh = texture(t_rgh, u).r;
		det = texture(t_detail, p.xz * detail_scale).rgb;
		vec3 t = unpack(texture(t_nrm, u).rgb);
		n_view = normalize((VIEW_MATRIX * vec4(t.x, max(t.z, 0.2), -t.y, 0.0)).xyz);
	} else {
		vec3 w = pow(abs(on), vec3(6.0));
		w /= w.x + w.y + w.z;
		vec2 ux = p.zy * scale, uy = p.xz * scale, uz = p.xy * scale;
		base = texture(t_col, ux).rgb * w.x + texture(t_col, uy).rgb * w.y + texture(t_col, uz).rgb * w.z;
		rgh = texture(t_rgh, ux).r * w.x + texture(t_rgh, uy).r * w.y + texture(t_rgh, uz).r * w.z;
		float ds = detail_scale / scale;
		det = texture(t_detail, ux * ds).rgb * w.x + texture(t_detail, uy * ds).rgb * w.y + texture(t_detail, uz * ds).rgb * w.z;
		if (has_chip) {
			chip = texture(t_chip, ux).r * w.x + texture(t_chip, uy).r * w.y + texture(t_chip, uz).r * w.z;
		}
		vec3 tx = unpack(texture(t_nrm, ux).rgb), ty = unpack(texture(t_nrm, uy).rgb), tz = unpack(texture(t_nrm, uz).rgb);
		vec3 n = on * 1.0 + vec3(0.0, -tx.y, tx.x) * w.x + vec3(ty.x, 0.0, -ty.y) * w.y + vec3(tz.x, -tz.y, 0.0) * w.z;
		n_view = normalize((VIEW_MATRIX * vec4(world ? normalize(n) : normalize(mat3(MODEL_MATRIX) * n), 0.0)).xyz);
	}
	vec3 m = has_mask ? texture(t_mask, UV).rgb : vec3(1.0, 0.0, 0.0);
	float occ = m.r;
	float wear = smoothstep(0.38, 0.95, m.g + (rgh - 0.45) * 0.7 + (det.b - 0.35) * 0.55) * edge;
	float grime = smoothstep(0.12, 0.75, m.b * (0.75 + 0.8 * rgh)) * dirt;

	// the scan, re-tinted
	base = mean + (base - mean) * contrast;
	float l = dot(base, vec3(0.3, 0.55, 0.15));
	vec3 col = max(mix(vec3(l), base, saturation), vec3(0.0)) * tint * COLOR.rgb * v_tone;
	if (stain > 0.0) {                    // no two stones from quite the same bed
		col *= mix(vec3(1.0), vec3(1.1, 0.98, 0.86), fract(v_seed * 7.31)) * mix(vec3(1.0), vec3(0.93, 1.0, 1.03), fract(v_seed * 3.77));
	}
	float r = mix(rough_lo, rough_hi, clamp(rgh, 0.0, 1.0));
	float met = metallic;
	if (damp > 0.0) {
		float wet = smoothstep(0.5, 0.64, texture(t_rgh, opos.xz * 0.043).r * 0.5 + texture(t_rgh, opos.zx * 0.019 + 0.3).r * 0.5 + (0.5 - rgh) * 0.35) * damp;
		col *= mix(1.0, 0.55, wet);
		r = mix(r, 0.3, wet);
		float pool = smoothstep(0.9, 1.0, wet) * smoothstep(0.75, 0.35, rgh) * step(0.9, on.y) * damp;  // standing water
		n_view = normalize(mix(n_view, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, pool * 0.9));
		r = mix(r, 0.2, pool);
	}
	if (stain > 0.0) {
		float run = textureLod(t_rgh, wpos.xy * vec2(0.15, 0.017), 2.5).r * 0.6 + textureLod(t_rgh, wpos.xy * 0.04 + 0.4, 4.0).r * 0.4;
		float s = smoothstep(run_lo, run_lo + run_soft, run) * stain * (v_seed > 0.0 ? smoothstep(0.35, 0.8, fract(v_seed * 5.13)) * 1.4 : 1.0);
		col *= mix(vec3(1.0), stain_col * 1.6, s);
		r = mix(r, r * 0.75, s);
	}
	if (soot > 0.0) {
		vec3 wn = world ? on : normalize(mat3(MODEL_MATRIX) * on);
		col *= mix(vec3(1.0), vec3(0.42, 0.37, 0.34), smoothstep(0.3, 0.9, -wn.y) * soot);
		col *= mix(vec3(1.0), vec3(0.62, 0.58, 0.55), smoothstep(0.6, 0.95, abs(wn.x)) * soot);
	}
	// oxide, thickest where it is sheltered
	float ox = clamp((1.0 - occ) * 1.5 + m.b * 0.8 + (rgh - 0.2) * 0.7, 0.0, 1.0) * tarnish;
	col = mix(col, col * tarnish_col * 2.2, ox);
	r += ox * 0.2;
	// bare metal at the edges, and where the paint has chipped
	float bare = max(wear, has_chip ? smoothstep(0.35, 0.65, chip * chip_flat + m.g * 0.9) * edge : 0.0);
	col = mix(col, edge_col, bare);
	met = mix(met, edge_metal, bare);
	r = mix(r, edge_rough, bare);
	// marks
	float sc = det.r * scratches;
	r += sc * 0.35 + (det.g - 0.2) * fingers;
	col *= 1.0 + sc * 0.4;
	if (has_marks && on.y > 0.5) {
		vec3 k = texture(t_marks, (opos.xz - marks_box.xy) / marks_box.zw).rgb;
		col = mix(col, col * vec3(0.24, 0.2, 0.18), clamp(k.r * 1.25, 0.0, 0.92));
		r = mix(r, r * 0.6, k.r * step(k.r, 0.6));
		col = mix(col, marks_pale, k.g * 0.26);
		r += k.g * 0.25;
		col = mix(col, vec3(0.3, 0.25, 0.19), k.b * 0.12);
		r = mix(r, 0.9, k.b * 0.45);
	}
	col *= mix(1.0, occ * occ, contact);
	// grime
	col = mix(col, dirt_col, grime);
	met = mix(met, 0.0, grime * 0.85);
	r = mix(r, 0.85, grime);

	ALBEDO = col;
	METALLIC = met;
	SPECULAR = specular;
	NORMAL = n_view;
	// where the surface bends inside a pixel, its highlight widens instead of sparkling
	vec3 nx = dFdx(n_view), ny = dFdy(n_view);
	float bendy = min(0.5 * (dot(nx, nx) + dot(ny, ny)), 0.22);
	// (never a perfect mirror: the key light's glint would overflow the frame buffer and leave black pixels)
	ROUGHNESS = clamp(sqrt(r * r + bendy), 0.13, 1.0);
	AO = occ;
	AO_LIGHT_AFFECT = 0.55;
	CLEARCOAT = coat * (1.0 - bare) * (1.0 - grime);
	CLEARCOAT_ROUGHNESS = max(coat_rough, 0.13) + det.g * 0.15 * fingers;
}
