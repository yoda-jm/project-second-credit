shader_type spatial;
// The jungle outside the way out: a photograph far behind the opening (it slides as the camera moves), bright and soft as
// an eye used to the dark sees it. Ours (CC BY-SA 4.0); the picture is Poly Haven's (CC0).
render_mode unshaded, shadows_disabled;
uniform sampler2D view : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 at;
varying vec3 eye;

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(at - eye);
	vec2 far = at.xy + d.xy / max(abs(d.z), 0.2) * 5.0;         // five metres beyond
	vec2 u = vec2(far.x / 7.0 + 0.5, 0.66 - (far.y - 1.0) / 7.0);
	vec3 c = textureLod(view, u, 1.5).rgb;
	c = c * c * 5.0 + c * 0.9 + vec3(0.12, 0.15, 0.1) + smoothstep(1.0, 2.6, at.y) * 0.25;
	ALBEDO = c;
}
