shader_type spatial;
// Blades of grass: each tuft takes the colour of the lawn it grows from, darker at its foot, some of it dry, and bends in
// the breeze. Ours (CC BY-SA 4.0).
render_mode cull_disabled, diffuse_burley;
#include "res://games/lanternlinks/shaders/links_lawn.gdshaderinc"
varying vec3 col;

void vertex() {
	vec2 at = MODEL_MATRIX[3].xz;
	float m;
	float d;
	vec3 c = lawn(at, m, d);
	float up = UV.y;
	float r = fract(sin(dot(at, vec2(41.3, 289.1))) * 9137.3);
	c = mix(c, dot(c, vec3(0.33)) * vec3(1.5, 1.2, 0.6), step(0.86, fract(r * 7.0 + UV.x * 3.0)) * 0.7);
	col = c * mix(0.4, 1.45, up) * (0.8 + 0.4 * fract(UV.x * 7.3 + r));
	float t = TIME * 1.6 + at.x * 1.1 + at.y * 0.7;
	VERTEX.x += (sin(t) + 0.5 * sin(t * 2.3)) * 0.008 * up * up;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	BACKLIGHT = col * 0.35;
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
}
