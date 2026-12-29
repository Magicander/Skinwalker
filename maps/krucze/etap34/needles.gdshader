shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint;
uniform float cutoff;
uniform bool grass;
varying float contact;
void vertex(){
	vec3 anchor=MODEL_MATRIX[3].xyz;
	float d=distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz,anchor);
	float bend=smoothstep(grass?.22:.65,grass?.74:6.,VERTEX.y);
	float t=TIME*(grass?1.35:.86)+dot(anchor.xz,vec2(.52,.33));
	VERTEX.xz+=bend*(grass?.037:.049)*vec2(sin(t)+.32*sin(t*2.15+VERTEX.z*2.),.6*cos(.82*t));
	contact=smoothstep(0.,grass?.53:1.75,VERTEX.y);
	if(grass)VERTEX*=1.-smoothstep(20.,27.,d);
}
void fragment(){
	vec4 tex=texture(diffuse_map,UV);
	ALPHA=tex.a;
	ALPHA_SCISSOR_THRESHOLD=cutoff-.12*smoothstep(9.,42.,-VERTEX.z);
	float y=dot(tex.rgb,vec3(.27,.58,.15));
	if(grass) tex.rgb=mix(tex.rgb,vec3(.94,1.24,.64)*y,.68);
	ALBEDO=mix(tex.rgb,vec3(y),.17)*tint*COLOR.rgb*mix(.57,1.14,contact);
	NORMAL=normalize(mix(FRONT_FACING?NORMAL:-NORMAL,VIEW_MATRIX[1].xyz,.44));
	ROUGHNESS=.93;
}
