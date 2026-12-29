shader_type sky;
render_mode use_quarter_res_pass;

// Stationary stratiform cloud cover. Computed on the reduced sky pass, not over the foliage.
float hash(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float value_noise(vec2 p){
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
uniform vec3 hours = vec3(0.);
void sky(){
	if (AT_QUARTER_RES_PASS || AT_CUBEMAP_PASS){
		vec3 d=EYEDIR;
		vec2 q=(d.xz/(max(0.,d.y)+.076))*vec2(1.7,2.4)+vec2(17.,8.);
		float v=0.;
		float gain=.54;
		for(int i=0;i<5;i++){
			v+=value_noise(q)*gain;
			q=mat2(vec2(1.83,.78),vec2(-.78,1.83))*q+5.25;
			gain*=.485;
		}
		float cloud=smoothstep(.22,.82,v);
		vec3 high=mix(vec3(.091,.126,.159),vec3(.35,.404,.44),cloud);
		vec3 horizon=vec3(.434,.486,.508);
		vec3 light=mix(horizon,high,smoothstep(.002,.56,d.y));
		if (LIGHT0_ENABLED) {
			float dot_sun=max(dot(d,LIGHT0_DIRECTION),0.);
			light+=vec3(.39,.34,.28)*pow(dot_sun,7.)*(.42+.58*cloud);
		}
		vec3 day=mix(vec3(.097,.119,.133),light,smoothstep(-.47,.009,d.y));
		vec3 source=LIGHT0_DIRECTION;
		float align=max(0.,dot(d,source));
		float rim=exp(-abs(d.y-.027)*12.);
		float streak=exp(-abs(d.y-.095)*26.)*(.25+.75*cloud);
		vec3 dusk=mix(vec3(.022,.024,.036),vec3(.155,.155,.174),cloud);
		dusk+=vec3(.78,.117,.048)*(rim*.51+streak)*(.12+pow(align,3.));
		vec3 night=mix(vec3(.004,.007,.013),vec3(.042,.057,.077),cloud);
		night+=vec3(.27,.34,.43)*(.14*pow(align,12.)+.56*pow(align,90.))*(.2+.8*cloud);
		vec3 dawn=mix(vec3(.093,.116,.135),vec3(.29,.335,.329),cloud);
		dawn+=vec3(.32,.33,.29)*(rim+.56*pow(align,7.))*(.6+.4*cloud);
		COLOR=day*(1.-dot(hours,vec3(1.)))+dusk*hours.x+night*hours.y+dawn*hours.z;
		if (AT_QUARTER_RES_PASS) ALPHA=cloud;
	} else {
		COLOR=QUARTER_RES_COLOR.rgb;
		if(hours.y>.001){
			float r=length(EYEDIR-LIGHT0_DIRECTION);
			float disc=1.-smoothstep(.021,.0225,r);
			float veil=.28+.72*smoothstep(.15,.83,QUARTER_RES_COLOR.a);
			COLOR+=hours.y*vec3(.88,.94,1.)*veil*(disc*2.35+.36*exp(-r*22.));
		}
	}
}
