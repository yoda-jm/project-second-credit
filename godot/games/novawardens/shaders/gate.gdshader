shader_type spatial;
// Nova Wardens: what hangs in the gate: a skin of dark with slow threads of light drawn to its rim. CC BY-SA 4.0.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://games/novawardens/shaders/nova.gdshaderinc"
uniform float surge = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 0.985) { discard; }
	float a = atan(p.y, p.x) / 6.28318;
	float turn = a + 0.10 / (r + 0.25) + TIME * 0.004;
	float t1 = texture(t_detail, vec2(turn * 3.0, r * 0.35 - TIME * 0.010)).b;
	float t2 = texture(t_detail, vec2(turn * 7.0 + 0.3, r * 0.22 + TIME * 0.014)).r;
	float thread = exp(-pow((t1 - t2) / 0.05, 2.0));
	float edge = pow(r, 9.0);
	vec3 hue = mix(mix(neon_a, neon_b, smoothstep(-0.6, 0.6, p.x + p.y * 0.4)), vec3(1.0, 0.05, 0.03), alarm * 0.85);
	vec3 c = hue * (edge * 0.40 + thread * (0.018 + 0.16 * pow(r, 4.0)) + 0.010);
	c += hue * surge * (0.25 * exp(-pow((r - (1.0 - surge) * 0.9) / 0.10, 2.0)) + 0.1 * edge);
	ALBEDO = ADD(c);
}
