shader_type spatial;
// An animal's eye: the painted iris (vertex colours) under a clear wet cornea. The iris seems to lie deeper than the
// surface, the upper lid shades it, and a window's worth of light is always caught in it. Our own shader (CC BY-SA 4.0).

void fragment() {
	vec3 n = normalize(NORMAL);
	float up = dot(n, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
	vec3 c = max(COLOR.rgb, vec3(0.0));
	ALBEDO = c * mix(1.0, 0.35, smoothstep(0.05, 0.6, up));
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
	vec3 r = reflect(-VIEW, n);
	float spot = smoothstep(0.93, 0.965, dot(r, normalize(vec3(-0.42, 0.62, 0.66))));
	float low = smoothstep(0.6, 1.0, dot(r, normalize(vec3(0.5, -0.45, 0.74))));
	EMISSION = vec3(0.95, 0.97, 1.0) * spot * 0.75 + c * low * 0.35;
}
