shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform sampler2D skin:source_color,filter_linear_mipmap_anisotropic;
uniform float strength=0.;
varying vec3 p;
void vertex(){p=VERTEX*6.608;}
float pane(vec2 center,vec2 size){
	vec2 q=abs(p.zy-center)-size+vec2(.068);
	float sdf=length(max(q,0.))+min(max(q.x,q.y),0.)-.068;
	return 1.-smoothstep(-.025,.01,sdf);
}
void fragment(){
	float a=0.;
	if(p.x< -1.13){
		a=.52*pane(vec2(-2.40,1.82),vec2(.493,.262))
			+pane(vec2(-.22,1.83),vec2(.686,.26))
			+.32*pane(vec2(.99,2.0),vec2(.16,.26));
		a*=1.-pane(vec2(.37,1.89),vec2(.16,.175));
	}else if(p.x>1.13){
		a=.62*pane(vec2(1.14,1.74),vec2(.55,.262))
			+pane(vec2(-.76,1.82),vec2(.34,.14))
			+.38*pane(vec2(-2.38,1.72),vec2(.48,.25));
	}
	float fabric=dot(texture(skin,UV).rgb,vec3(.3,.55,.15));
	float falloff=exp(-abs(p.z+.56)*.55-abs(p.y-2.14)*1.1);
	ALBEDO=vec3(1.,.445,.154)*strength*a*falloff*clamp(.055+fabric*2.,.07,.62);
}