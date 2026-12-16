shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform float energy = 1.0;

// Ribbon edges use U alone. Starbursts and motes supply both axes.
void fragment() {
	float d = max(0.0, 1.-length(UV));
	float halo = d*d;
	float core = smoothstep(.81, 1., d);
	ALBEDO = COLOR.rgb * (.91 * halo + .41 * core) + vec3(.47)*core*core;
	ALPHA = COLOR.a*energy;
}
