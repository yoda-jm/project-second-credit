shader_type spatial;
// Tinplate Turbo: flocked grass, leaves and pebbles, each its own colour; blades are lit as the ground they stand on,
// whichever side of them shows. Ours (CC BY-SA 4.0).
render_mode cull_disabled;
varying vec3 n;

void vertex() {
	n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	NORMAL = n;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
