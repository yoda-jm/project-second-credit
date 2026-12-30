shader_type spatial;
// Inkstorm: the hall's floor round the pool: dark plates, and lines of light that run to it and fade in the dark. CC BY-SA 4.0.
render_mode unshaded, shadows_disabled;
#include "res://games/inkstorm/shaders/ink.gdshaderinc"
uniform float close = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec2 g = p / 1.6;
	vec2 id = floor(g);
	vec2 f = fract(g);
	float seam = smoothstep(0.022, 0.008, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
	float wear = texture(t_detail, p * 0.21).b;
	float brush = texture(t_detail, p * vec2(0.3, 3.0) + hash(id)).r * 0.4 - 0.2;
	vec3 n = normalize(vec3((hash(id) - 0.5) * 0.05 + brush * 0.06, 1.0, (hash(id + 9.0) - 0.5) * 0.05));
	vec3 metal = vec3(0.030, 0.034, 0.045) * (0.5 + wear);
	vec3 col = metal * env(reflect(v, n), 1.8) * 2.4 * (1.0 - seam * 0.8);
	vec2 out_ = max(abs(p) - vec2(7.0, 5.4), 0.0);                    // how far from the frame
	float d = length(out_);
	col += (p.x < 0.0 ? neon_a : neon_b) * 0.026 * exp(-d * 1.1);
	// the lines
	bool side = abs(p.x) / 7.0 > abs(p.y) / 5.4;
	float across = side ? p.y : p.x;
	float along = side ? abs(p.x) : abs(p.y);
	float k = floor(across / 0.8 + 0.5);
	float on = step(0.62, hash(vec2(k, side ? sign(p.x) * 3.0 : sign(p.y) * 5.0)));
	float x = across - k * 0.8;
	float line = smoothstep(0.03, 0.008, abs(x)) * on;
	float run = exp(-pow(fract(along * 0.12 + now * 0.22 + k * 0.37) * 9.0, 2.0));
	col += (hash(vec2(k, 3.0)) < 0.5 ? neon_a : neon_b) * line * (0.16 + 1.6 * run) * exp(-d * 0.35);
	col = mix(col, mix(neon_a, neon_b, 0.5 + 0.5 * sin(atan(p.x, -p.y) + 3.94)) * 0.10, close * smoothstep(6.0, 15.0, length(p)));
	col *= max(close, smoothstep(17.0, 5.0, length(p * vec2(0.8, 1.0))));
	ALBEDO = OUT(col);
}
