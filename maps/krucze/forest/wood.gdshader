shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bump : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(1.);
uniform float root_length = 0.8;
varying float contact;
void vertex(){
	contact = smoothstep(-.04,root_length,VERTEX.y);
}
void fragment(){
	ALBEDO = texture(diffuse_map,UV).rgb*tint*COLOR.rgb*mix(.60,1.,contact);
	NORMAL_MAP = texture(bump,UV).rgb;
	NORMAL_MAP_DEPTH = .73;
	SPECULAR = .21;
	ROUGHNESS = .91;
}
