shader_type spatial;
// Prism Breaker: the slab the game is played on: polished stone, the sun through the glass on it, and what stands on it
// mirrored in its polish. CC BY-SA 4.0.
#include "res://games/prism/shaders/bench.gdshaderinc"
uniform sampler2D t_stone_rgh : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 beads[6];               // steel balls: where, and how near the stone
uniform vec4 discs[8];              // what turns or rolls on it: x, z, radius, height
uniform vec4 rail = vec4(0.0, 0.0, 1.0, 0.0);      // the paddle: x, z, half its length, 1 if there
uniform vec4 beams[8];               // light from the paddle: x, z, strength
varying vec3 wpos;
varying vec3 v_sun;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 col = stone(wpos.xz);
	vec3 det = texture(t_detail, wpos.xz * 0.11).rgb;
	vec3 fine = texture(t_detail, wpos.zx * 0.43 + 0.2).rgb;
	float wear = smoothstep(0.55, 0.85, det.b * 0.7 + fine.b * 0.4);
	col *= 1.0 - 0.10 * wear;
	v_sun = through(wpos) * window(wpos);
	float ao = nook(wpos);
	for (int i = 0; i < 6; i++) {
		if (beads[i].w > 0.0) {
			vec2 o = wpos.xz - beads[i].xz;
			ao *= 1.0 - 0.85 * exp(-dot(o, o) * 65.0) * beads[i].w;
		}
	}
	// Every shadow on the stone is worked out, so that it is sharp at the foot and soft farther off.
	vec2 fall = sun_dir.xz / sun_dir.y;
	vec2 over = wpos.xz + fall * 0.62;                       // the tray's rails
	v_sun *= smoothstep(-0.045, 0.045, 6.5 - abs(over.x)) * smoothstep(-0.045, 0.045, over.y + 8.5);
	if (rail.w > 0.5 && abs(wpos.x - rail.x) < rail.z + 1.2 && abs(wpos.z - rail.y) < 1.2) {
		float s = 1.0;
		for (int i = 0; i < 18; i++) {
			float h = 0.02 + float(i) * 0.02;
			vec2 q = wpos.xz + fall * h - rail.xy - vec2(0.0, i > 11 ? 0.0 : 0.05);
			vec2 d = abs(q) - vec2(i > 11 ? 0.3 : rail.z, i > 11 ? 0.05 : 0.15);
			float away = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - 0.03;
			s = min(s, smoothstep(-0.01 - h * 0.05, 0.01 + h * 0.05, away));
		}
		v_sun *= s;
	}
	for (int i = 0; i < 8; i++) {
		if (discs[i].z > 0.0) {
			float s = 1.0;
			for (int k = 0; k < 4; k++) {
				float h = discs[i].w * (0.1 + 0.4 * float(k));
				float r = discs[i].z * sqrt(max(1.0 - pow(float(k) * 0.33 - 0.33, 2.0) * 1.4, 0.05));
				s = min(s, smoothstep(-0.01 - h * 0.05, 0.01 + h * 0.05, length(wpos.xz + fall * h - discs[i].xy) - r));
			}
			v_sun *= s;
			vec2 o = wpos.xz - discs[i].xy;
			ao *= 1.0 - 0.6 * exp(-dot(o, o) * 30.0);
		}
	}
	for (int i = 0; i < 6; i++) {                     // the shadow of a ball, softer the farther it falls
		if (beads[i].w > 0.0) {
			vec3 c = beads[i].xyz - wpos;
			float t = dot(c, sun_dir);
			float off = length(c - sun_dir * t);
			float soft = 0.012 + max(t, 0.0) * 0.045;
			v_sun *= mix(1.0, smoothstep(0.18 - soft, 0.18 + soft, off), step(0.0, t));
		}
	}
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(vec3((fine.r - 0.5) * 0.006 + (det.b - 0.5) * 0.008, 1.0, (fine.b - 0.5) * 0.008));
	vec3 r = reflect(v, n);
	float f = 0.04 + 0.96 * pow(1.0 - clamp(-dot(v, n), 0.0, 1.0), 5.0);
	float gloss = 1.0 - 0.55 * wear - 0.25 * smoothstep(0.6, 0.8, fine.r);
	vec3 mirror = trace(wpos + vec3(0.0, 0.001, 0.0), r, 3.2, 10);
	for (int i = 0; i < 6; i++) {
		if (beads[i].w > 0.0) {
			vec3 c = beads[i].xyz - wpos;
			float t = dot(c, r);
			float off = length(c - r * t);
			float hit = smoothstep(0.186, 0.176, off) * step(0.0, t);
			mirror = mix(mirror, vec3(0.08) + sun_col * 0.02, hit);
		}
	}
	vec3 beam = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		if (beams[i].z > 0.0) {
			vec2 o = wpos.xz - beams[i].xy;
			beam += vec3(1.0, 0.03, 0.015) * (exp(-abs(o.x) * 34.0) * 5.0 + exp(-dot(o * vec2(1.0, 0.5), o) * 5.0) * 0.5) * smoothstep(0.55, 0.3, abs(o.y)) * beams[i].z;
		}
	}
	ALBEDO = OUT(col);
	AO = ao;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = OUT(mirror * f * gloss + col * beam);
}

void light() {
	float l = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION);
	DIFFUSE_LIGHT += l * LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? v_sun : vec3(1.0));
}
