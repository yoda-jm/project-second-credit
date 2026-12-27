shader_type spatial;
// Tinplate Turbo: oil or water spilt on the asphalt, a dark film with a ragged thin edge that shows by what it mirrors.
// Ours (CC BY-SA 4.0).
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform float oily = 1.0;
uniform float place = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(3.3, 2.6);
	float a = texture(cloud, p * 0.16 + place).r;
	float b = texture(cloud, p * 0.6 + place * 1.7).r;
	float a0 = texture(cloud, vec2(place)).r;      // the middle is always covered
	float r = length(p * vec2(0.62, 0.82)) + (a - a0) * 1.6 + (b - 0.5) * 0.5;
	float depth = smoothstep(1.0, 0.45, r);
	float film = smoothstep(1.1, 1.05, r);
	float damp = smoothstep(1.35, 1.05, r);
	// thin oil splits the light into bands of colour, faintly
	float th = r * 9.0 + b * 7.0;
	vec3 bands = 0.5 + 0.5 * cos(vec3(th, th + 2.1, th + 4.2));
	vec2 rim = smoothstep(vec2(0.0), vec2(0.1), min(UV, 1.0 - UV));
	ALBEDO = mix(vec3(0.022, 0.02, 0.018), vec3(0.008) + bands * 0.02 * (1.0 - depth), oily);
	// a puddle shows a broken piece of the bright window above it
	float glint = smoothstep(0.42, 0.75, texture(cloud, p * 0.12 + place * 2.3).r);
	EMISSION = vec3(0.13, 0.14, 0.15) * (0.3 + glint) * depth * (1.0 - oily) + bands * vec3(0.05, 0.045, 0.06) * film * mix(1.0, 0.3, depth) * oily;
	ROUGHNESS = mix(0.75, mix(0.16, 0.08, depth), film);
	SPECULAR = mix(0.3, mix(0.75, 0.3, oily), film);
	ALPHA = mix(damp * 0.42, mix(0.8, 0.96, depth), film) * rim.x * rim.y;
}
