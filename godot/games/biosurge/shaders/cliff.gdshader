shader_type spatial;
// Biosurge: the walls of the way: a rail of light exactly where they hurt, a shelf behind it, and below it the hive's flank going
// down into the abyss: plates, seams, galleries lit from within. island = 1: the same on a block that stands in the way.
render_mode unshaded, shadows_disabled, cull_disabled;
#include "res://games/biosurge/shaders/bio.gdshaderinc"
uniform float island = 0.0;
varying vec3 wpos;
varying vec3 wnrm;
varying vec2 at;                                                  // along the wall, how far out from its edge
void vertex() {
	if (island < 0.5) {                                           // x: out from the edge; UV.x: which wall
		float z = (MODEL_MATRIX * vec4(0.0, 0.0, VERTEX.z, 1.0)).z;
		vec2 e = edges(z);
		vec2 e2 = edges(z - 0.5);
		float s = UV.x < 0.5 ? -1.0 : 1.0;
		float slope = (UV.x < 0.5 ? e2.x - e.x : e2.y - e.y) / 0.5;
		at = vec2(-z, VERTEX.x);
		NORMAL = normalize(vec3(-s * NORMAL.x, NORMAL.y, -s * slope * NORMAL.x));
		VERTEX.x = (UV.x < 0.5 ? e.x : e.y) + s * VERTEX.x;
	} else {
		at = UV;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = NORMAL;
}
void fragment() {
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(wnrm);
	vec3 col;
	if (n.y > 0.35 || wpos.y > 0.0) {                              // the rail and the shelf
		float wear = texture(t_detail, vec2(at.x * 0.4, at.y)).b;
		float brush = texture(t_detail, vec2(at.x * 0.3, at.y * 5.0)).r - 0.5;
		vec3 metal = vec3(0.085, 0.095, 0.125) * (0.6 + 0.7 * wear);
		n = normalize(n + vec3(brush * 0.1, 0.0, brush * 0.1));
		col = metal * (env(reflect(v, n), 1.6) * 1.6 + 0.03);
		float seam = smoothstep(0.035, 0.012, abs(fract(at.x * 0.5) - 0.5) * 2.0);
		col *= 1.0 - 0.7 * seam;
		col += neon_b * smoothstep(0.055, 0.03, abs(at.y - 0.70)) * step(0.18, fract(at.x * 0.5 + 0.09)) * step(fract(at.x * 0.5 + 0.09), 0.82) * 0.30;
		float rail = exp(-pow((at.y - 0.11) / 0.075, 2.0));
		float run = pow(0.5 + 0.5 * sin(at.x * 1.1 - now * 5.0), 14.0);
		col += mix(neon_a, vec3(1.0), 0.12 + 0.5 * pow(rail, 6.0)) * rail * (0.95 + 0.9 * run);
		col += neon_a * exp(-max(at.y - 0.11, 0.0) * 3.4) * 0.16;
		col += lamplight(wpos, n, v, metal * 1.4 + 0.02, 24.0);
	} else {
		float y = -wpos.y;
		vec2 g = vec2(at.x / 1.5 + 0.5 * mod(floor(y / 1.1), 2.0), y / 1.1);
		vec2 id = floor(g);
		vec2 f = fract(g);
		float k = hash(id);
		float wear = texture(t_detail, vec2(at.x, y) * 0.3 + k).b;
		vec3 metal = mix(vec3(0.07, 0.08, 0.11), vec3(0.19, 0.21, 0.26), step(0.7, k)) * (0.6 + 0.7 * wear);
		float seam = smoothstep(0.05, 0.02, min(min(f.x, 1.0 - f.x) * 1.4, min(f.y, 1.0 - f.y)));
		n = normalize(n + vec3((k - 0.5) * 0.2, (fract(k * 9.0) - 0.4) * 0.3, (fract(k * 5.0) - 0.5) * 0.2));
		col = metal * (env(reflect(v, n), 1.8) * 2.0 + 0.05 + neon_a * 0.10 * exp(-y * 0.9)) * (1.0 - 0.8 * seam);
		float gallery = step(0.86, hash(vec2(floor(at.x / 4.5), id.y) + 7.0)) * step(0.30, f.y) * step(f.y, 0.62);
		col += mix(vec3(1.0, 0.66, 0.34), neon_b, step(0.5, hash(vec2(id.y, 3.0)))) * gallery * step(0.25, fract(at.x * 3.0)) * 0.75;
		float vein = smoothstep(0.05, 0.02, abs(f.y - 0.06)) * step(0.72, hash(vec2(id.y, 1.0)));
		col += neon_a * vein * (0.30 + 1.2 * pow(0.5 + 0.5 * sin(at.x * 0.8 + now * 4.0 + id.y), 12.0));
		col += lamplight(wpos, n, v, metal * 1.6 + 0.02, 24.0);
	}
	ALBEDO = OUT(air(col, wpos, CAMERA_POSITION_WORLD));
}
