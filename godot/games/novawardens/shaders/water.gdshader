shader_type spatial;
// Nova Wardens: the bay: black water, still between long low waves. What stands behind is drawn a second time upside down below
// it (view3d/nova_bay.gd) and seen through it, stirred; the fleet, the rail and the shields before it are worked out here.
// CC BY-SA 4.0.
render_mode unshaded, shadows_disabled, depth_draw_always;
#include "res://games/novawardens/shaders/nova.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D field : filter_linear, repeat_disable;            // 56 x 64: what glows in the plane of play, 4 pixels to one
uniform float level = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec2 swell(vec2 p) {
	vec2 a = texture(t_detail, p * vec2(0.020, 0.050) + vec2(TIME * 0.006, TIME * 0.010)).rb;
	vec2 b = texture(t_detail, p * vec2(0.071, 0.150) - vec2(TIME * 0.013, TIME * 0.004)).br;
	return (a + b - 1.0);
}
void fragment() {
	vec3 to = wpos - CAMERA_POSITION_WORLD;
	float away = length(to);
	vec3 v = to / away;
	vec2 s = swell(wpos.xz) * smoothstep(260.0, 10.0, away);
	vec2 uv = SCREEN_UV + vec2(s.x * 0.010, s.y * 0.045) * min(1.0, 14.0 / away + 0.12);
	vec3 back = textureLod(screen, clamp(uv, vec2(0.001), vec2(0.999)), 0.0).rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	back = pow(back, vec3(2.2));
#endif
	vec3 n = normalize(vec3(s.x * 0.10, 1.0, s.y * 0.16));
	vec3 r = reflect(v, n);
	float fres = mix(0.35, 1.0, pow(1.0 - clamp(-dot(v, n), 0.0, 1.0), 3.0));
	vec3 c = back * fres * 0.85 + vec3(0.002, 0.005, 0.010);
	if (r.z < 0.0 && wpos.z > 0.0) {                                   // before the field: the fleet hangs in the water
		vec3 hit = wpos + r * (wpos.z / -r.z);
		vec2 f = vec2(hit.x / 11.2, 1.0 - hit.y / 12.8);
		if (f.x > 0.0 && f.x < 1.0 && f.y > 0.0 && f.y < 1.0) {
			vec3 g = texture(field, f).rgb * 0.5 + texture(field, f + vec2(0.0, 0.012)).rgb * 0.25 + texture(field, f - vec2(0.0, 0.012)).rgb * 0.25;
			c += g * g * 0.75 * fres;
		}
	}
	for (int i = 0; i < 6; i++) {                                       // the long shine of a lamp
		if (lamps[i].w <= 0.0) { continue; }
		vec3 l = lamps[i].xyz - wpos;
		vec3 at = normalize(l);
		float g = pow(max(dot(r, at), 0.0), 60.0);
		c += lamp_cols[i] * min(lamps[i].w, 6.0) * g * 0.35 / (1.0 + dot(l, l) * 0.05);
	}
	c = mix(c, rim_light() * 0.95, 1.0 - exp(-max(away - 60.0, 0.0) / 260.0));
	ALBEDO = OUT(c);
}
