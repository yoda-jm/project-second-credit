shader_type spatial;
render_mode cull_disabled;
// The Compatibility renderer hands colours over as they are on the screen, not as light: there they are turned into light
// on the way in and back on the way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define OUT(c) (c)
#endif
// The cave's flyers: the vertex colour says what is wing (R); INSTANCE_CUSTOM.x is each one's own beat.
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic;
uniform float beat = 9.0;
uniform float swing = 1.0;       // radians up
uniform float swing_down = 0.5;
uniform float hinge = 0.03;
uniform vec3 swap : source_color = vec3(0.0);   // the colour that takes the place of the wings' orange (black: none)
uniform float glow = 0.0;        // light of its own
uniform vec3 glow_col : source_color = vec3(1.0, 0.5, 0.1);
uniform vec3 lantern = vec3(0.0, 0.0, 0.0);      // the lit end of a firefly, in the model
uniform float lantern_r = 0.0;
uniform float clear_wings = 0.0;

varying float wing;
varying vec3 op;
varying flat float beat_at;

void vertex() {
	wing = COLOR.r;
	op = VERTEX;
	float t = TIME * beat + INSTANCE_CUSTOM.x * 6.28;
	beat_at = INSTANCE_CUSTOM.x;
	float a = mix(-swing_down, swing, 0.5 + 0.5 * sin(t));
	a -= 0.25 * wing * smoothstep(0.1, 0.5, abs(VERTEX.x)) * cos(t);      // the tips lag behind
	float side = sign(VERTEX.x);
	float r = max(abs(VERTEX.x) - hinge, 0.0) * step(0.01, wing);
	if (r > 0.0) {
		VERTEX.x = side * (hinge + r * cos(a) - VERTEX.y * sin(a) * 0.0);
		VERTEX.y += r * sin(a);
		NORMAL = normalize(vec3(NORMAL.x * cos(a) - side * NORMAL.y * sin(a), side * NORMAL.x * sin(a) + NORMAL.y * cos(a), NORMAL.z));
	}
	COLOR = vec4(1.0);
}

void fragment() {
	vec4 c = texture(t_col, UV);
	c.rgb = LIN(c.rgb);
	vec3 a = c.rgb;
	float orange = clamp((a.r - a.b) * 1.6, 0.0, 1.0);
	float l = dot(a, vec3(0.4, 0.5, 0.1));
	float shine = 0.0;
	if (dot(LIN(swap), LIN(swap)) > 0.0) {
		float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.5);
		vec3 s = mix(LIN(swap), LIN(swap).brg, fres * 0.55);       // scales that turn from violet to blue as they tilt
		a = mix(a, s * (0.35 + 1.5 * l), orange);
		shine = orange;
	}
	ALBEDO = OUT(a);
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ALPHA = mix(c.a, c.a, wing);
	ROUGHNESS = mix(0.6, 0.3, shine);
	METALLIC = shine * 0.25;
	SPECULAR = 0.5;
	vec3 e = vec3(0.0);
	if (glow > 0.0) { e += a * LIN(glow_col) * glow * shine; }
	if (lantern_r > 0.0) {
		float k = smoothstep(lantern_r, lantern_r * 0.35, distance(op, lantern)) * (1.0 - wing);
		e += LIN(glow_col) * k * (5.0 + 2.5 * sin(TIME * 3.0 + beat_at * 6.28));
	}
	EMISSION = OUT(e);
	BACKLIGHT = OUT(a * wing * 0.7);
}
