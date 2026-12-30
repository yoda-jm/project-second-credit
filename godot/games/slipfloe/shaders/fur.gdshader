shader_type spatial;
render_mode cull_back, specular_disabled;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define ART(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define ART(c) (c)
#endif
// Fur: the same skinned body drawn again and again, each time a little further out, keeping only the strands that reach
// that far (art/textures/strands.png). The strands lie along the body from nose to tail and down the legs, in locks; roots
// sit in the shade of the others and tips catch the light. The coat's colours are the model's own vertex colours, their alpha how long the hair is there.
// Our own shader (CC BY-SA 4.0).

uniform float shell = 0.0;                  // 0 at the skin, 1 at the longest tips
uniform float len = 0.02;                   // the longest strand, in the model's metres
uniform float density = 5.0;                // tiles of the strand map per metre, across the lay
uniform vec3 back = vec3(0.0, -0.28, -1.0);   // the way the hair lies on the body
uniform float leg_top = 0.17;               // below this the hair runs down the legs
uniform float root = 0.58;                  // how dark it is between the hairs
uniform float clump = 1.0;                  // how much the coat parts into locks
uniform float coated = 0.0;                 // 1: the coat is a picture (t_coat), the vertex colours only shade it
uniform vec3 dye = vec3(1.0);
uniform float blush = 0.5;
uniform float bleach = 0.0;                 // how far a coloured coat is taken to white
uniform sampler2D t_coat : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D t_strand : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 op;
varying vec3 on;
varying vec3 tint;
varying float down;
varying vec3 comb;
uniform vec3 fill = vec3(0.2);            // light from the snow and the sky all round, that gets in between the hairs

void vertex() {
	op = VERTEX;
	on = NORMAL;
	down = smoothstep(leg_top * 1.15, leg_top * 0.75, VERTEX.y);
	vec3 lay = mix(back, vec3(0.0, -1.0, -0.1), down);
	vec3 along = lay - NORMAL * dot(lay, NORMAL);
	float l = len * COLOR.a;
	VERTEX += (NORMAL * (shell - 0.25 * shell * shell) * 0.8 + along * shell * shell * 1.5) * l;
	comb = (MODELVIEW_MATRIX * vec4(along, 0.0)).xyz;
	tint = COLOR.rgb;
}

vec3 look(vec2 across_along) {
	return texture(t_strand, across_along * vec2(1.0, 0.24)).rgb;    // drawn out along the lay
}

void fragment() {
	if (IN_SHADOW_PASS && shell > 0.0) {      // only the skin casts a shadow: hairs shading each other are a grey sparkle
		discard;
	}
	vec3 w = pow(abs(normalize(on + vec3(1e-5))), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 p = op * density;
	vec3 slow = texture(t_strand, vec2(p.z + p.x, p.y) * 0.21).rgb - 0.5;
	p += slow.gbg * 0.16;                                            // the lay wanders
	vec3 back_side = look(p.yz), down_side = look(p.zy), top = look(p.xz), front = look(p.xy);
	float s = mix(back_side.r, down_side.r, smoothstep(0.35, 0.65, down)) * w.x + top.r * w.y + front.r * w.z;
	s /= max(max(w.x, max(w.y, w.z)), 0.4);
	float lock = texture(t_strand, vec2(p.x + p.y, p.z * 0.4) * 0.8 + 0.3).g;
	float locks = mix(0.7, smoothstep(0.3, 0.7, lock), clump);
	// too far away to tell the hairs apart: an even coat, not a sparkle
	float far = smoothstep(0.075, 0.24, min(length(dFdx(p)), length(dFdy(p))) * 0.5 + max(length(dFdx(p)), length(dFdy(p))) * 0.5);
	s = mix(s, 0.52, far);
	locks = mix(locks, 0.55, far);
	if (shell > 0.0 && s * (0.72 + 0.5 * locks) < 0.06 + shell * 0.6) {
		discard;
	}
	vec3 c = pow(clamp(tint, vec3(0.001), vec3(1.0)), vec3(1.1));   // (multisampling can carry a colour past its ends)
	if (coated > 0.5) {
		vec3 hair = texture(t_coat, UV + (vec2(slow.r, slow.b) * 0.006 + (s - 0.5) * vec2(0.004, 0.006)) * (1.0 - far)).rgb;   // hairs of one colour run into the next
		float ginger = smoothstep(0.12, 0.45, (hair.r - hair.b) / max(hair.r, 0.01));
		hair = mix(min(hair, vec3(0.7)), vec3(0.69, 0.68, 0.665) * (0.85 + 0.35 * dot(hair, vec3(0.33))), bleach * max(ginger, 0.8));
		c *= hair * mix(vec3(1.2, 1.17, 1.12), dye, ginger * (1.0 - bleach)) * mix(1.0, 0.78, bleach);
	}
	c *= mix(vec3(1.0), vec3(1.0, 0.76, 0.7), blush * smoothstep(0.35, 0.9, -on.y));      // skin through the thin hair below
	c *= 1.0 + 0.16 * (s - 0.5) * (1.0 - far);
	float grey = dot(c, vec3(0.33));
	c = mix(c, vec3(grey) * vec3(1.05, 1.0, 0.92), 0.22 * (1.0 - locks));
	ALBEDO = c * (0.86 + 0.22 * locks) * mix(mix(root, 0.85, far), 1.0, sqrt(max(shell, 0.0)));
	ROUGHNESS = 1.0;
	// (no RIM nor BACKLIGHT: both take light from lamps behind the animal, and the tips sparkle over a dark skin)
	AO = mix(root, 1.0, shell);
	AO_LIGHT_AFFECT = 0.35;
	// a soft sheen across the strands, the way hair shines
	vec3 t = normalize(comb + vec3(1e-5));
	NORMAL = normalize(NORMAL - t * 0.25 * shell);
	EMISSION = ART(ALBEDO * fill * (0.45 + 0.55 * shell) * (0.75 + 0.25 * on.y));
	ALBEDO = ART(ALBEDO);
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float wrap = clamp((d + 0.45) / 1.45, 0.0, 1.0);
	float shade = mix(ATTENUATION, sqrt(ATTENUATION), 0.6);                          // no hard line across a coat
	vec3 t = normalize(comb + vec3(1e-5));
	float th = dot(t, normalize(LIGHT + VIEW));                                      // hair shines in a band across its lay
	float band = pow(sqrt(max(1.0 - th * th, 0.0)), 28.0) * smoothstep(-0.1, 0.4, d);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * clamp(dot(LIGHT, -VIEW) * 0.5 + 0.5, 0.0, 1.0);
	DIFFUSE_LIGHT += (wrap * wrap + rim * 0.5) * shade * LIGHT_COLOR / PI;
	SPECULAR_LIGHT += band * shade * LIGHT_COLOR * 0.018 * shell;
}
