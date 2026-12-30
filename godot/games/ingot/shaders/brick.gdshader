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
uniform float depth = 13.0;         // how far down the building goes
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
	vec3 an = abs(wn);
	vec2 q = an.z > 0.6 ? wp.xy : an.y > 0.6 ? wp.xz + 0.31 : wp.zy + 0.57;        // the stains lie on the face they are seen on
	vec3 big = texture(t_clouds, q * 0.05).rgb;
	vec3 mid = texture(t_clouds, q * 0.23).rgb;
	vec3 fine = texture(t_clouds, q * 1.3).rgb;
	c = mix(c, LIN(textureLod(t_col, vec2(0.5), 9.0).rgb), 0.42);        // cousins, not strangers
	c *= 1.5 * pick.y;
	c = mix(vec3(dot(c, vec3(0.35, 0.45, 0.2))), c, 0.86) * vec3(1.0, 0.93, 0.80);
	vec2 rim = min(u, 1.0 - u) * vec2(2.0, 1.0);
	float edge = smoothstep(0.17, 0.0, min(rim.x, rim.y) + (fine.g - 0.5) * 0.12);
	// lime left at the edges by the mortar, soot in broad patches, damp salts
	c = mix(c, vec3(0.30, 0.265, 0.22) * (0.6 + fine.r * 0.7), edge * smoothstep(0.35, 0.75, mid.g) * 0.7);
	c *= mix(1.0, 0.55, edge * smoothstep(0.55, 0.25, mid.g));
	c = mix(c, c * vec3(0.42, 0.40, 0.39), smoothstep(0.30, 0.90, big.b * 0.9 + mid.b * 0.2) * 0.75);
	float run = texture(t_clouds, vec2(q.x * 0.42, q.y * 0.03)).g * 0.55 + texture(t_clouds, vec2(q.x * 1.5, q.y * 0.06)).g * 0.45;      // rain and rust ran here
	float front = smoothstep(0.7, 0.95, wn.z);
	c *= mix(1.0, 0.5, front * smoothstep(0.52, 0.78, run) * 0.8);
	c = mix(c, vec3(0.27, 0.25, 0.225), front * smoothstep(0.62, 0.95, (1.0 - big.g) * 0.75 + fine.g * 0.35) * smoothstep(0.4, 0.7, run) * 0.3);
	float low = wp.y + depth;          // damp drawn up from the ground
	c *= mix(1.0, 0.45, smoothstep(2.6, 0.2, low + mid.g * 1.5));
	float down = smoothstep(0.6, 0.95, -wn.y);        // the vaults over the lamps: smoked grey
	c = mix(c, vec3(dot(c, vec3(0.35, 0.45, 0.2))) * vec3(1.0, 0.95, 0.90), down * 0.85) * mix(1.0, 0.34, down);
	float side = smoothstep(0.6, 0.95, an.x);
	c = mix(c, vec3(dot(c, vec3(0.35, 0.45, 0.2))) * vec3(1.05, 0.95, 0.86), side * 0.70) * mix(1.0, 0.80, side);        // the lamps are orange enough
	// what is walked on: grey with dust, polished in the middle
	float up = smoothstep(0.75, 0.95, wn.y);
	float grit = smoothstep(0.24, 0.0, min(rim.x, rim.y) + (fine.r - 0.5) * 0.16);
	c = mix(c, vec3(dot(c, vec3(0.35, 0.45, 0.2))) * vec3(1.06, 0.97, 0.88), up * 0.55);
	c = mix(c, c * 0.45 + vec3(0.062, 0.055, 0.047) * (0.7 + 0.6 * mid.g), up * 0.9);
	c = mix(c, vec3(0.085, 0.072, 0.058) * (0.6 + 0.8 * fine.g), up * grit * 0.8);           // sand swept into the joints
	c *= mix(1.0, 0.72 + 0.4 * smoothstep(0.35, 0.65, mid.r), up);
	vec3 n = normalize(NORMAL);
	vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
	vec2 ux = dFdx(UV), uy = dFdy(UV);
	vec3 T = normalize(cross(py, n) * ux.x + cross(n, px) * uy.x + 1e-6);
	vec3 B = normalize(cross(py, n) * ux.y + cross(n, px) * uy.y + 1e-6);
	NORMAL = normalize(n + (T * t.x + B * t.y) * (1.1 - 0.6 * up));
	ALBEDO = ART(c);
	ROUGHNESS = clamp(0.55 + r * 0.5 - up * 0.12 * mid.r, 0.5, 1.0);
	SPECULAR = 0.3;
}
