shader_type spatial;
// The mountains. Their fine relief, the gullies and the shadows of the summits come from maps worked out beforehand by
// tools/frostpeak_mountains.py (the sun never moves). Snow holds on what is not too steep and in the gullies; elsewhere
// photographed limestone, seen from three sides. Forest floor on the lower slopes (vertex green), glacier ice (vertex red).

uniform sampler2D t_cliff_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_cliff_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_crag_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_snow_wind_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;
uniform sampler2D t_valley_slope : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_valley_light : filter_linear_mipmap, repeat_disable;
uniform vec3 snow : source_color = vec3(0.89, 0.91, 0.94);
uniform vec3 snow_shade : source_color = vec3(0.8, 0.85, 0.93);
uniform vec3 ice : source_color = vec3(0.72, 0.84, 0.93);

varying vec3 wpos;
varying vec3 wnorm;
varying vec2 masks;
varying float sunlit;

vec3 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy).rgb * w.x + texture(t, p.xz).rgb * w.y + texture(t, p.xy).rgb * w.z;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	masks = COLOR.rg;
}

void fragment() {
	vec2 uv = (wpos.xz - vec2(100.0, 0.0)) / 6000.0 + 0.5;
	vec3 sl = texture(t_valley_slope, uv).rgb;
	vec3 li = texture(t_valley_light, uv).rgb;
	float gl = smoothstep(0.1, 0.5, masks.r);
	float rim = smoothstep(1000.0, 1080.0, length(wpos.xz - vec2(100.0, 0.0)));
	vec3 nm = normalize(vec3(-(sl.r - 0.5) * 6.0, 1.0, -(sl.g - 0.5) * 6.0));
	nm = normalize(mix(wnorm, nm, rim * (1.0 - gl)));
	vec3 w = pow(abs(nm), vec3(4.0));
	w /= (w.x + w.y + w.z);
	float n1 = texture(t_cloud, wpos.xz / 310.0).r;
	float n2 = texture(t_cloud, wpos.xz / 61.0 + wpos.y / 90.0).r;
	// the rock: two scans at three sizes
	vec3 rock = mix(tri(t_cliff_col, wpos / 260.0, w), tri(t_cliff_col, wpos.zyx / 97.0, w), 0.4);
	rock *= mix(vec3(1.0), tri(t_crag_col, wpos / 47.0, w) / 0.41, 0.35);
	rock *= mix(0.72, 1.18, n1) * mix(vec3(1.0, 0.98, 0.95), vec3(0.93, 0.96, 1.0), n2);
	rock *= mix(1.0, 0.8, smoothstep(0.3, 0.8, sl.b) * 0.6);
	// snow by steepness: ledges and gullies keep it, buttresses shed it
	float steep = length(vec2(sl.r - 0.5, sl.g - 0.5)) * 6.0;
	steep = mix(length(wnorm.xz) / max(wnorm.y, 0.05), steep, rim);
	vec3 rn = tri(t_cliff_nrm, wpos / 260.0, w) - 0.5;
	// sheer walls: ledges and gullies too small for the map, which hold snow and cut the face up
	float sheer = smoothstep(1.4, 2.6, steep);
	vec2 wall = vec2(wpos.x * 0.8 + wpos.z * 0.6 + n1 * 60.0, wpos.y);
	wall.y += (n1 - 0.5) * 260.0 + wall.x * 0.22;     // beds tilted and folded
	float ledge = texture(t_cloud, wall / vec2(270.0, 95.0)).r;
	float gully = texture(t_cloud, wall / vec2(120.0, 1300.0) + 0.3).r;
	float g2 = texture(t_cloud, (wall + vec2(9.0, 0.0)) / vec2(120.0, 1300.0) + 0.3).r;
	float l2 = texture(t_cloud, (wall + vec2(0.0, 5.0)) / vec2(270.0, 95.0)).r;
	rock *= mix(1.0, mix(0.55, 1.2, smoothstep(0.3, 0.65, gully)) * mix(0.7, 1.12, smoothstep(0.3, 0.7, ledge)), sheer);
	nm = normalize(nm + sheer * (vec3(0.8, 0.0, 0.6) * (gully - g2) * 9.0 + vec3(0.0, 1.0, 0.0) * (ledge - l2) * 5.0));
	steep = mix(steep, 1.75, sheer);
	float hold = 1.5 - steep + sheer * ((ledge - 0.5) * 2.4 + (0.45 - gully) * 3.0 + (n2 - 0.5) * 0.5) + (texture(t_cloud, vec2(wpos.x + wpos.z, wpos.y * 5.0) / 420.0).r - 0.5) * 1.1 + (sl.b - 0.35) * 0.9 + (n2 - 0.5) * 0.35 + (n1 - 0.5) * 0.9 + (rn.g + rn.r) * 0.8 + clamp((wpos.y - 200.0) / 1400.0, 0.0, 0.35) + (li.b - 0.5) * 0.5;
	float s = max(smoothstep(-0.26, 0.24, hold), gl);
	vec3 wind = texture(t_snow_wind_nrm, wpos.xz / 83.0).rgb;
	vec3 sc = mix(snow_shade, snow, clamp(0.35 + wind.b * 0.6, 0.0, 1.0));
	vec3 col = mix(rock * 0.62, sc, s);
	// under the trees: litter, stems and shade; the trees themselves stand on it
	float fr = masks.g * (1.0 - gl);
	float under = smoothstep(0.35, 0.75, fr + (n2 - 0.5) * 0.7);
	col = mix(col, col * vec3(0.42, 0.47, 0.5), under * 0.75);
	// the glacier: old ice showing blue where the snow has blown off, split across its flow
	float crack = texture(t_cloud, vec2(wpos.x / 34.0 + n1 * 1.4, wpos.z / 210.0)).r;
	float open_ice = smoothstep(0.56, 0.7, crack) * gl;
	col = mix(col, ice * mix(0.55, 1.0, n2), open_ice * 0.85);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, mix(0.8, 0.4, open_ice), s);
	SPECULAR = 0.25;
	AO = mix(0.55, 1.0, smoothstep(0.75, 0.3, li.g)) * mix(0.75, 1.0, smoothstep(0.85, 0.35, li.b));
	vec3 bn = nm + rn.rbg * vec3(1.0, 0.0, 1.0) * (1.0 - s) * 1.6 + vec3(wind.r - 0.5, 0.0, wind.g - 0.5) * s * 0.9;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(bn), 0.0)).xyz);
	sunlit = mix(1.0, li.r, rim);

}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? sunlit : 1.0);
}
