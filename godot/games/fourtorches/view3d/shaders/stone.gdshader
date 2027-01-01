shader_type spatial;
// The dungeon's stones, laid by the hundred (torch_stone.gd): a scan mapped by the world and moved for each stone, so no
// two are twins. INSTANCE_CUSTOM: x tone, y seed, z how deep in the rock (walls fade to black away from the halls),
// w damp. Our own shader (CC BY-SA 4.0).
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rgh : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scale = 0.45;
uniform vec3 tint : source_color = vec3(0.6);
uniform float saturation = 0.5;
uniform float bump = 1.3;
uniform float rough_lo = 0.55;
uniform float rough_hi = 1.0;
uniform float damp = 0.0;
varying vec3 wpos;
varying vec3 wnrm;
varying flat vec4 inst;

void vertex() {
	inst = INSTANCE_CUSTOM;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 w = max(pow(abs(n), vec3(6.0)) - 0.02, 0.0);        // most of a stone faces one way: read only what shows
	w /= w.x + w.y + w.z;
	vec3 p = (wpos + inst.y * vec3(37.0, 23.0, 51.0)) * scale;
	vec3 px = dFdx(wpos) * scale, py = dFdy(wpos) * scale;
	vec3 c = vec3(0.0);
	float r = 0.0;
	vec3 b = n;
	if (w.x > 0.0) {
		c += textureGrad(t_col, p.zy, px.zy, py.zy).rgb * w.x;
		r += textureGrad(t_rgh, p.zy, px.zy, py.zy).r * w.x;
		vec2 t = textureGrad(t_nrm, p.zy, px.zy, py.zy).rg * 2.0 - 1.0;
		b += vec3(0.0, -t.y, t.x) * w.x * bump;
	}
	if (w.y > 0.0) {
		c += textureGrad(t_col, p.xz, px.xz, py.xz).rgb * w.y;
		r += textureGrad(t_rgh, p.xz, px.xz, py.xz).r * w.y;
		vec2 t = textureGrad(t_nrm, p.xz, px.xz, py.xz).rg * 2.0 - 1.0;
		b += vec3(t.x, 0.0, -t.y) * w.y * bump;
	}
	if (w.z > 0.0) {
		c += textureGrad(t_col, p.xy, px.xy, py.xy).rgb * w.z;
		r += textureGrad(t_rgh, p.xy, px.xy, py.xy).r * w.z;
		vec2 t = textureGrad(t_nrm, p.xy, px.xy, py.xy).rg * 2.0 - 1.0;
		b += vec3(t.x, -t.y, 0.0) * w.z * bump;
	}
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(vec3(l), c, saturation) * tint * inst.x;
	c *= mix(vec3(1.0), vec3(1.12, 0.98, 0.84), fract(inst.y * 7.3)) * mix(vec3(1.0), vec3(0.9, 1.0, 1.06), fract(inst.y * 3.7));
	// damp patches, broad and uneven: darker, and they catch the torches
	float wet = smoothstep(0.5, 0.62, texture(t_rgh, wpos.xz * 0.047).r * 0.6 + texture(t_rgh, wpos.zx * 0.021 + 0.3).r * 0.4 + (0.5 - r) * 0.3) * damp;
	ALBEDO = c * mix(1.0, 0.6, wet) * (1.0 - inst.z);
	ROUGHNESS = mix(mix(rough_lo, rough_hi, r), 0.3, wet);
	SPECULAR = 0.35 * (1.0 - inst.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(b), 0.0)).xyz);
}
