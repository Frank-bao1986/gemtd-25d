shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform sampler2D meadow : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D route_map : filter_linear, repeat_disable;
uniform float grid_weight = 1.0;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(.1031,.1030,.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y)*p.z);
}

void fragment() {
	vec2 uv = ground / vec2(textureSize(route_map, 0));
	vec3 art = texture(meadow, uv).rgb;
	vec2 trail = texture(route_map, uv).rg;
	vec3 grass = art * vec3(.84, .91, .88) + vec3(.022, .046, .064);
	float lum = dot(art, vec3(.25, .63, .12));
	grass = mix(grass,vec3(.04,.122,.162),.32);
	grass *= vec3(.77,.79,.85);
	vec2 grain = texture(meadow,fract(uv.yx*3.2)).rg;
	vec2 stone = (ground + .102*grain) * vec2(1.74,2.45);
	stone.x += .5*floor(stone.y);
	float tone = hash(floor(stone));
	vec2 p = abs(fract(stone)-.5);
	float gap = length(max(p-.31, vec2(0.))) + (grain.y-.4)*.08;
	float curb = smoothstep(.143,.223,gap);
	vec3 dirt = vec3(.59,.427,.262) * (.71+.513*lum);
	vec3 paving = mix(vec3(.462,.392,.31),vec3(.792,.711,.543),tone);
	paving *= .87 + grain.x*.53 - curb*.47;
	paving += .075*smoothstep(.085,.143,gap)*(1.-curb);
	vec3 road = mix(dirt,paving, .71*smoothstep(.37,.91,trail.r));
	float mask = smoothstep(.298,.675,trail.r+(grain.y-.42)*.415+(lum-.34)*.304);
	vec3 albedo = mix(grass,road,mask);
	// Shared grid stays visible while planning. At combat zoom it recedes.
	vec2 edge = abs(fract(ground)-.5);
	float seam = smoothstep(.462,.498,max(edge.x,edge.y));
	float corner = smoothstep(.447,.491,min(edge.x,edge.y));
	float checker = mod(floor(ground.x)+floor(ground.y),2.);
	albedo *= 1. - grid_weight * (.187*seam+.059*checker)*(1.-mask*.62);
	albedo += vec3(.227,.19,.102)*corner*grid_weight;
	albedo *= 1.-smoothstep(.116,.747,trail.g)*.71;
	float edge_shade = smoothstep(.36,.53,max(abs(uv.x-.5),abs(uv.y-.5)));
	ALBEDO = albedo * (1.-edge_shade*.31) * (1.-mask*.32);
	ROUGHNESS = 1.;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.,1.,0.,0.)).xyz);
}
