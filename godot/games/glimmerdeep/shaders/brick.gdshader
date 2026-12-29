shader_type spatial;
// The Compatibility renderer hands colours over as they are on the screen, not as light: there they are turned into light
// on the way in and back on the way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define OUT(c) (c)
#endif
// One brick a piece: INSTANCE_CUSTOM.x picks a photographed brick from the atlas (4 x 8), .y its tone, .z mirrors it,
// .w makes it one of the magic wall's, whose clay turns to glass and glows from inside.
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D t_nrm : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D t_rgh : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 soot : source_color = vec3(0.09, 0.075, 0.065);
uniform float magic_on = 0.0;

varying flat vec4 pick;
varying vec3 wp;

void vertex() {
	pick = INSTANCE_CUSTOM;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 u = clamp(UV, 0.0, 1.0);
	if (mod(pick.z, 2.0) >= 1.0) { u.x = 1.0 - u.x; }
	if (pick.z >= 2.0) { u.y = 1.0 - u.y; }
	float i = floor(pick.x + 0.5);
	vec2 at = (vec2(mod(i, 4.0), floor(i / 4.0)) + 0.05 + u * 0.9) / vec2(4.0, 8.0);
	vec3 c = LIN(texture(t_col, at).rgb);
	vec3 t = texture(t_nrm, at).rgb * 2.0 - 1.0;
	if (mod(pick.z, 2.0) >= 1.0) { t.x = -t.x; }
	if (pick.z >= 2.0) { t.y = -t.y; }
	float r = texture(t_rgh, at).r;
	float cl = texture(t_cloud, wp.xy * 0.09 + wp.z * 0.1).r;
	float cf = texture(t_cloud, wp.xy * 0.63 + 0.4).r;
	c = c * 1.75 * LIN(tint) * pick.y;
	vec2 rim = min(u, 1.0 - u) * vec2(2.4, 1.0);
	float edge = smoothstep(0.16, 0.0, min(rim.x, rim.y));
	c = mix(c, LIN(soot) * 1.4, edge * 0.5);
	c = mix(c, LIN(soot), smoothstep(0.5, 0.95, cl * 0.75 + cf * 0.4) * 0.65);
	c = mix(c, vec3(0.42, 0.37, 0.33), smoothstep(0.62, 0.9, cf * 0.7 + (1.0 - cl) * 0.4) * 0.35);   // lime bloom
	vec3 n = normalize(NORMAL);
	// the brick's own frame, from how its picture lies
	vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
	vec2 ux = dFdx(UV), uy = dFdy(UV);
	vec3 T = normalize(cross(py, n) * ux.x + cross(n, px) * uy.x + 1e-6);
	vec3 B = normalize(cross(py, n) * ux.y + cross(n, px) * uy.y + 1e-6);
	NORMAL = normalize(n + (T * t.x + B * t.y) * 0.9);
	ALBEDO = OUT(c);
	ROUGHNESS = clamp(0.55 + r * 0.6, 0.6, 1.0);
	SPECULAR = 0.3;
	if (pick.w > 0.5) {
		float vein = smoothstep(0.12, 0.0, abs(texture(t_cloud, wp.xy * 0.37 + TIME * 0.012).r - 0.5));
		vec3 deep = vec3(0.2, 0.07, 0.42);
		ALBEDO = OUT(mix(c * vec3(0.55, 0.42, 0.85), deep, 0.45 + 0.4 * vein));
		ROUGHNESS = mix(0.32, 0.12, vein);
		SPECULAR = 0.7;
		float beat = 0.6 + 0.4 * sin(TIME * 5.0 + wp.x * 2.0);
		EMISSION = OUT(vec3(0.5, 0.16, 1.0) * (vein * (0.5 + 2.6 * magic_on * beat) + magic_on * 0.25 + 0.03));
	}
}
