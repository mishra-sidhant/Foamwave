shader_type particles;
render_mode disable_force,disable_velocity;
uniform sampler2DArray displacement_field : repeat_enable,filter_linear;
uniform sampler2DArray slope_field : repeat_enable,filter_linear;
uniform vec4 spans;
uniform vec2 wind;
uniform float ocean_time;
uniform float reach=57.;
uint mix_bits(uint k){k=(k^(k>>16u))*2246822519u;k=(k^(k>>13u))*3266489917u;return k^(k>>16u);}
float rand1(inout uint k){k=mix_bits(k+1597334677u);return float(k>>8u)/16777216.;}
float gust_noise(vec2 p){
	vec2 cell=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	vec4 keys=vec4(dot(cell,vec2(127.1,311.7)))+vec4(0.,127.1,311.7,438.8);
	vec4 values=fract(sin(keys)*4375.5453);
	return mix(mix(values.x,values.y,f.x),mix(values.z,values.w,f.x),f.y);
}
void start(){
	uint seed=mix_bits(NUMBER+RANDOM_SEED);
	vec2 q=EMISSION_TRANSFORM[3].xz+(vec2(rand1(seed),rand1(seed))-.5)*reach*2.;
	vec2 side=vec2(-wind.y,wind.x);
	vec2 local=vec2(dot(q,wind),dot(q,side));
	float gust=gust_noise(local*vec2(.100,.139)-vec2(ocean_time*.36,.023*ocean_time));
	vec4 d=vec4(0.);
	float breaking=0.;
	for(int i=0;i<4;i++){
		vec4 n=textureLod(slope_field,vec3(q/spans[i],float(i)),0.);
		d+=textureLod(displacement_field,vec3(q/spans[i],float(i)),0.);
		breaking=max(breaking,n.z*(i<2?1.:(i==2?.56:.0)));
	}
	float chance=smoothstep(.09,.36,breaking)*smoothstep(.27,.72,gust)*smoothstep(-1.0,1.0,d.w);
	if(rand1(seed)>chance){ACTIVE=false;}
	else{
		float radius=rand1(seed), shape=rand1(seed);
		float toss=rand1(seed);
		float lift=.64+3.5*toss*toss+clamp(d.w*.67,-.2,1.85);
		float drift=rand1(seed)*2.4+clamp(breaking*2.,0.,1.);
		vec2 flight=wind*drift+side*(rand1(seed)-.5)*3.8;
		CUSTOM=vec4(0.,radius,shape,.50+rand1(seed)*.57);
		TRANSFORM[3].xyz=vec3(q.x+d.x,d.y+.075,q.y+d.z);
		VELOCITY=vec3(flight.x,lift,flight.y);
		COLOR=vec4(1.);
	}
}
void process(){
	CUSTOM.x+=DELTA;
	float t=CUSTOM.x/CUSTOM.w;
	if(t>=1.){ACTIVE=false;}
	else{
		VELOCITY.xz+=(wind*7.-VELOCITY.xz)*(1.-exp(-(.31+.40*CUSTOM.y)*DELTA));
		VELOCITY.y-=mix(9.81,8.6,CUSTOM.y)*DELTA;
		TRANSFORM[3].xyz+=VELOCITY*DELTA;
		if(t>.16 && VELOCITY.y<0.){
			vec2 p=TRANSFORM[3].xz;
			vec2 q=p;
			for(int j=0;j<2;j++){
				vec2 h=vec2(0.);
				for(int i=0;i<4;i++)h+=textureLod(displacement_field,vec3(q/spans[i],float(i)),0.).xz;
				q=mix(q,p-h,.8);
			}
			float y=0.;
			for(int i=0;i<4;i++)y+=textureLod(displacement_field,vec3(q/spans[i],float(i)),0.).y;
			if(TRANSFORM[3].y<y)ACTIVE=false;
		}
		COLOR.a=smoothstep(0.,.09,t)*(1.-smoothstep(.60,1.,t));
	}
}
