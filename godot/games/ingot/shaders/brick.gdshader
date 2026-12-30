shader_type spatial;
// The Compatibility renderer hands colours over as they are on the screen, not as light: there they are turned into light
// on the way in and back on the way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define ART(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define ART(c) (c)
#endif
// One brick a piece: INSTANCE_CUSTOM.x picks a photographed brick from the atlas (4 x 8), .y its tone, .z mirrors it,
// .w how loose it is: its mortar gone, the edges crumbling. CC BY-SA 4.0.
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D t_nrm : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D t_rgh : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D t_clouds : filter_linear_mipmap, repeat_enable;      // grain, middling, large
varying flat vec4 pick;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	pick = INSTANCE_CUSTOM;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 u = clamp(UV, 0.0, 1.0);
	float mx = mod(pick.z, 2.0) >= 1.0 ? -1.0 : 1.0, my = pick.z >= 2.0 ? -1.0 : 1.0;
	if (mx < 0.0) { u.x = 1.0 - u.x; }
	if (my < 0.0) { u.y = 1.0 - u.y; }
	float i = floor(pick.x + 0.5);
	vec2 at = (vec2(mod(i, 4.0), floor(i / 4.0)) + 0.05 + u * 0.9) / vec2(4.0, 8.0);
	vec3 c = LIN(texture(t_col, at).rgb);
	vec3 t = (texture(t_nrm, at).rgb * 2.0 - 1.0) * vec3(mx, my, 1.0);
	float r = texture(t_rgh, at).r;
	vec3 big = texture(t_clouds, wp.xy * 0.055 + wp.z * 0.1).rgb;
	vec3 mid = texture(t_clouds, wp.xy * 0.31 + wp.z * 0.3).rgb;
	vec3 fine = texture(t_clouds, wp.xy * 1.3 + wp.zz * 1.1).rgb;
	c *= 1.5 * pick.y;
	c = mix(vec3(dot(c, vec3(0.35, 0.45, 0.2))), c, 0.86) * vec3(1.0, 0.93, 0.80);
	vec2 rim = min(u, 1.0 - u) * vec2(2.0, 1.0);
	float edge = smoothstep(0.17, 0.0, min(rim.x, rim.y) + (fine.g - 0.5) * 0.12);
	// lime left at the edges by the mortar, soot in broad patches, damp salts
	c = mix(c, vec3(0.30, 0.265, 0.22) * (0.6 + fine.r * 0.7), edge * smoothstep(0.35, 0.75, mid.g) * 0.7);
	c *= mix(1.0, 0.55, edge * smoothstep(0.55, 0.25, mid.g));
	c = mix(c, c * vec3(0.30, 0.28, 0.27), smoothstep(0.42, 0.85, big.b * 0.75 + mid.b * 0.35) * 0.85);
	c = mix(c, vec3(0.36, 0.33, 0.30), smoothstep(0.66, 0.95, fine.g * 0.45 + mid.r * 0.2 + (1.0 - big.g) * 0.45) * 0.4);
	// what is walked on: grey with dust, polished in the middle
	float up = smoothstep(0.75, 0.95, wn.y);
	c = mix(c, vec3(0.155, 0.135, 0.115) * (0.7 + 0.6 * mid.g), up * 0.55);
	vec3 n = normalize(NORMAL);
	vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
	vec2 ux = dFdx(UV), uy = dFdy(UV);
	vec3 T = normalize(cross(py, n) * ux.x + cross(n, px) * uy.x + 1e-6);
	vec3 B = normalize(cross(py, n) * ux.y + cross(n, px) * uy.y + 1e-6);
	NORMAL = normalize(n + (T * t.x + B * t.y) * 1.1);
	ALBEDO = ART(c);
	ROUGHNESS = clamp(0.55 + r * 0.5 - up * 0.12 * mid.r, 0.5, 1.0);
	SPECULAR = 0.3;
}
