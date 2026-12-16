shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert;
uniform sampler2D brush : source_color, filter_linear_mipmap, repeat_enable;
uniform bool jewel = false;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// Paint travels with the animated part. Two differently sized brush marks
	// break up flat facets without introducing screen-space shimmer.
	vec2 uv = local.xy + local.z * vec2(.49, .65);
	float stroke = texture(brush, uv * .134 + .28).g - .39;
	float wear = texture(brush, uv.yx * .349).r - .28;
	vec3 color = COLOR.rgb;
	// Compress painted highlights, especially ivory and gold under the key light.
	color = mix(color, sqrt(color), .12) * .94;
	float ridge = pow(1. - abs(dot(NORMAL,VIEW)), 3.);
	float face = dot(NORMAL,vec3(-.48,.82,.29));
	vec3 tint = mix(vec3(.79,.86,.99),vec3(1.04,1.,.86),smoothstep(-.66,.49,face));
	float highlight = max(max(color.r,color.g),color.b);
	vec3 bounce = vec3(.041,.046,.058)*(1.-smoothstep(.25,.91,face));
	vec3 paint = color*tint*(.805 + stroke*.84 + wear*.51) + bounce;
	ALBEDO = paint;
	ROUGHNESS = 1.;
	EMISSION = vec3(.093,.141,.175) * ridge;
	if (jewel) {
		float glint = pow(max(0.,dot(reflect(-VIEW,NORMAL),normalize(vec3(.42,.53,.37)))),13.);
		EMISSION += color * (.08 + highlight*.078) + vec3(.79,.88,1.)*(glint*.65 + ridge*.097);
	}
}
