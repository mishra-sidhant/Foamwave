shader_type sky;
uniform bool satta=false;
uniform bool use_daylight=false;
uniform vec3 to_light=vec3(0.,1.,0.);
uniform vec4 horizon_color : source_color;
uniform vec4 middle_color : source_color;
uniform vec4 zenith_color : source_color;
uniform vec4 disk_color : source_color;
uniform float disk_radius=.019;
uniform sampler2D paper_fibre : repeat_enable, filter_linear_mipmap;
uniform vec4 paper : source_color=vec4(.972,.941,.840,1.);
uniform vec4 graphite : source_color=vec4(.558,.555,.508,1.);
uniform vec4 warm : source_color=vec4(.911,.840,.683,1.);
uniform vec4 sea_haze : source_color=vec4(.670,.752,.689,1.);
uniform vec4 vermilion : source_color=vec4(.694,.242,.166,1.);
void sky(){
	float grain=texture(paper_fibre,SCREEN_UV*vec2(2.8125,1.582)).r-.50;
	float bleed=texture(paper_fibre,SKY_COORDS*vec2(17.,5.)).r-.50;
	vec3 col;
	if(use_daylight){
		float level=EYEDIR.y+bleed*.012;
		col=mix(horizon_color.rgb,middle_color.rgb,smoothstep(-.018,.145,level));
		col=mix(col,zenith_color.rgb,smoothstep(.095,.47,level));
		float separation=length(EYEDIR-to_light);
		float glow=1.-smoothstep(.018,.35,separation);
		col=mix(col,disk_color.rgb,glow*glow*.068);
		float disc=1.-smoothstep(disk_radius-.001,disk_radius+.001,separation);
		col=mix(col,disk_color.rgb,disc);
		COLOR=col*(1.+grain*.16)+grain*.002;
	} else {
		float alt=asin(clamp(EYEDIR.y,-1.,1.));
		if(satta){
			col=mix(sea_haze.rgb,paper.rgb,smoothstep(-.025,.19,alt+bleed*.014));
			col=mix(col,vermilion.rgb,smoothstep(.276,.415,alt+bleed*.018)*.84);
		}else{
			col=mix(graphite.rgb,paper.rgb,smoothstep(-.033,.104,alt+bleed*.011));
			col=mix(col,warm.rgb,smoothstep(.12,.46,alt)*.62);
		}
		if(!satta){
			float coast=.154+.026*sin(EYEDIR.x*4.+EYEDIR.z*2.)+.013*sin(EYEDIR.x*11.)+.006*bleed;
			float cloud=smoothstep(coast-.012,coast+.012,alt)*(1.-smoothstep(coast+.024,coast+.068,alt));
			col=mix(col,paper.rgb,cloud*.29);
		}
		COLOR=col*(1.+grain*.25)+grain*.014;
	}
}
