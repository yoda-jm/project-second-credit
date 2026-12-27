shader_type spatial;
// Scanned leaves: cut out, lit from both sides, a little light coming through, a breath of wind. Ours (CC BY-SA 4.0).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.02;
uniform vec3 mid = vec3(0.0);            // the crown: its middle and half size, so that its heart is dark
uniform vec3 half_size = vec3(0.0);
varying float shade;
varying float high;
uniform bool lawnlike = false;      // blades in a lawn take the light the ground does

void vertex() {
	shade = 1.0;
	high = VERTEX.y / 0.07;
	if (half_size.x > 0.0) {
		vec3 q = (VERTEX - mid) / half_size;
		shade = mix(0.28, 1.1, smoothstep(0.45, 1.0, length(q))) * mix(0.55, 1.0, smoothstep(-0.9, 0.3, q.y));
	}
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.3 + w.x * 0.8 + w.z * 0.6;
	float k = sway * clamp(VERTEX.y * 2.0, 0.0, 1.0);
	VERTEX.x += (sin(t) + 0.4 * sin(t * 2.7 + w.y * 3.0)) * k;
	VERTEX.z += (cos(t * 0.8) + 0.4 * sin(t * 3.1 + w.x * 5.0)) * k * 0.7;
}

void fragment() {
	vec4 c = texture(leaf, UV, -0.7);
	vec2 px = fwidth(UV * vec2(textureSize(leaf, 0)));
	float far = clamp(log2(max(max(px.x, px.y), 1.0)) * 0.3, 0.0, 1.0);        // small leaves blur into felt: keep their gaps and their contrast
	c.a = clamp((c.a - 0.5) * mix(1.0, 1.6, far) + mix(0.5, 0.36, far), 0.0, 1.0);
	float l = dot(c.rgb, vec3(0.3, 0.55, 0.15));
	vec3 col = c.rgb * tint * COLOR.rgb * shade * (half_size.x > 0.0 ? clamp(0.45 + l * 5.5, 0.5, 1.6) : 0.72);
	if (half_size.x > 0.0 && -VERTEX.z < 3.0) {       // a crown the camera flies through opens up before it
		c.a *= step(fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))), (-VERTEX.z - 1.2) / 1.8);
	}
	ALBEDO = col;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.38;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;      // the crown's own shape decides, not the card's side
	if (lawnlike) { col = l * vec3(1.35, 1.6, 0.42) * 1.5 * tint * mix(0.35, 1.0, clamp(high, 0.0, 1.0)); ALBEDO = col; NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); }
	BACKLIGHT = col * 0.4;
	ROUGHNESS = half_size.x > 0.0 ? 0.95 : 0.55;
	SPECULAR = lawnlike || half_size.x > 0.0 ? 0.0 : 0.3;     // a crown's smoothed normals would shine all along its outline
}
