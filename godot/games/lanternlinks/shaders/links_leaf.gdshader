shader_type spatial;
// Scanned leaves: cut out, lit from both sides, a little light coming through, a breath of wind. Ours (CC BY-SA 4.0).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.02;
uniform bool lawnlike = false;      // blades in a lawn take the light the ground does

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.3 + w.x * 0.8 + w.z * 0.6;
	float k = sway * clamp(VERTEX.y * 2.0, 0.0, 1.0);
	VERTEX.x += (sin(t) + 0.4 * sin(t * 2.7 + w.y * 3.0)) * k;
	VERTEX.z += (cos(t * 0.8) + 0.4 * sin(t * 3.1 + w.x * 5.0)) * k * 0.7;
}

void fragment() {
	vec4 c = texture(leaf, UV);
	vec3 col = c.rgb * tint * COLOR.rgb;
	ALBEDO = col;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.38;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;      // the crown's own shape decides, not the card's side
	if (lawnlike) { NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); }
	BACKLIGHT = col * 0.55;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
}
