shader_type spatial;
// Clear glass over the glow: bends what is behind it, darkens and greens towards its edges where the wall is seen end on,
// mirrors the room at grazing angles, and carries finger marks and dust. Our own shader (CC BY-SA 4.0).
render_mode cull_back, depth_draw_opaque, shadows_disabled;

uniform sampler2D t_detail : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 tint : source_color = vec3(0.62, 0.86, 0.76);
uniform float bend = 0.035;
uniform float marks = 0.35;
varying vec3 opos;
varying vec3 onrm;

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(normalize(onrm)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 d = texture(t_detail, opos.zy * 1.1).rgb * w.x + texture(t_detail, opos.xz * 1.1).rgb * w.y
		+ texture(t_detail, opos.xy * 1.1).rgb * w.z;
	float c = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float e = 1.0 - c;
	float f = 0.04 + 0.96 * pow(e, 5.0);
	float haze = clamp((d.g * 0.6 + d.r * 0.12 + d.b * 0.3) * marks, 0.0, 1.0);
	// the wall: a dark line, then the bright inner edge, close to the outline
	float wall = smoothstep(0.55, 0.8, e) * (1.0 - smoothstep(0.86, 0.97, e));
	float inner = smoothstep(0.5, 0.58, e) * (1.0 - smoothstep(0.58, 0.7, e));
	vec2 off = NORMAL.xy * bend * pow(e, 1.5) * vec2(1.0, -1.0) * 2.0 / max(-VERTEX.z * 0.2, 0.3);
	vec3 behind = textureLod(screen, SCREEN_UV - off, 0.0).rgb;
	behind *= mix(vec3(0.96, 0.985, 0.975), tint * 0.55, wall);
	ALBEDO = vec3(0.7, 0.75, 0.72) * (haze * 0.16 + inner * 0.05);
	EMISSION = behind * (1.0 - f) * (1.0 - haze * 0.12);
	METALLIC = 0.0;
	SPECULAR = 0.7;
	ROUGHNESS = 0.05 + 0.25 * haze;
}
