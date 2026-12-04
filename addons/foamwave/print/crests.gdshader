shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
#include "res://addons/foamwave/water/impact.gdshaderinc"
#include "res://addons/foamwave/print/pigment.gdshaderinc"
#include "res://addons/foamwave/print/light.gdshaderinc"
uniform sampler2DArray displacement_field : repeat_enable,filter_linear;
uniform sampler2DArray slope_field : repeat_enable,filter_linear;
uniform sampler2D woodcut : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec4 spans;
uniform vec2 wind;
uniform vec2 grid_center;
uniform float gale_water=0.;
uniform float crest_height=1.;
varying vec2 cut_uv;
varying float power;
varying float sun_facing;
varying float extent;
varying float ridge_u;
varying float white_base;
varying float peak_in_lane;

float ridge_height(vec2 q){
	return textureLod(displacement_field,vec3(q/spans.x,0.),0.).y+textureLod(displacement_field,vec3(q/spans.y,1.),0.).y;
}
void vertex(){
	vec2 side=vec2(-wind.y,wind.x);
	float v=VERTEX.x+floor(dot(grid_center,wind)/14.+.5)*14.;
	float u=VERTEX.z+floor(dot(grid_center,side)*2.+.5)*.5;
	vec2 center=side*u+wind*v;
	// A soft peak location is continuous as two crests exchange prominence.
	float weighted=0., total=0.;
	float base=ridge_height(center);
	for(int i=-5;i<=5;i++){
		float offset=float(i)*1.4;
		float w=i==0?1.:exp(clamp((ridge_height(center+wind*offset)-base)*5.8,-12.,12.));
		weighted+=w*offset;
		total+=w;
	}
	float along=weighted/max(total,.0001);
	vec2 q=center+wind*along;
	vec4 d=textureLod(displacement_field,vec3(q/spans.x,0.),0.)+textureLod(displacement_field,vec3(q/spans.y,1.),0.);
	float peak=d.y;
	d+=textureLod(displacement_field,vec3(q/spans.z,2.),0.);
	d+=textureLod(displacement_field,vec3(q/spans.w,3.),0.);
	vec4 low=textureLod(slope_field,vec3(q/spans.x,0.),0.);
	vec4 mid=textureLod(slope_field,vec3(q/spans.y,1.),0.);
	float relief_span=mix(4.,6.5,gale_water);
	float relief=peak-.5*(ridge_height(q+wind*relief_span)+ridge_height(q-wind*relief_span));
	float breaking=max(low.z,mid.z);
	float strength=smoothstep(.035,.33,relief)*smoothstep(.038,.27,breaking+.067*max(peak,0.));
	strength*=1.-smoothstep(4.5,6.2,abs(along));
	strength*=1.-smoothstep(54.,80.,distance(q,grid_center));
	float shoulder=.78+.22*sin(u*.71+v*.43+sin(u*.29));
	float finger=(satta?.99*crest_height:1.57)*strength*shoulder*(.72+.40*smoothstep(-.6,2.6,peak));
	// Foam volume tapers inside the lens clearance of the close waterline camera.
	float lens_distance=distance(q+d.xz,CAMERA_POSITION_WORLD.xz);
	float clearance=satta?smoothstep(2.9,7.1,lens_distance):smoothstep(.9,3.2,lens_distance);
	finger*=clearance*(1.+.34*gale_water*smoothstep(.8,4.5,peak));
	float t=UV.y;
	vec2 offset=wind*finger*(-1.22+1.63*t+(satta?.54:.87)*t*t)+side*finger*t*t*(.26+.24*sin(v*1.73+u*.46));
	vec2 xz=q+d.xz+offset;
	float y=d.y+disturbance(q+d.xz).x-.24+dot(low.xy+mid.xy,offset)*(1.-t)+finger*(sin(t*2.04)*1.10+t*.025);
	VERTEX=vec3(xz.x,y,xz.y)-MODEL_MATRIX[3].xyz;
	float sweep=.20*sin(u*.63+v*.27)+.17*sin(u*.19-v*.45);
	cut_uv=vec2(u/(satta?6.9*crest_spacing:12.7)+v*.137+sweep*.17,clamp((1.-t)*1.60,.004,.996));
	extent=t;
	ridge_u=u+v*.43;
	white_base=clamp(breaking*.92+(1.-(1.-low.w)*(1.-mid.w))*.87,0.,1.);
	power=satta?strength*clearance:strength;
	if(use_daylight){
		// The base follows the wave normal; the rolling lip turns into the wind.
		vec2 slope=low.xy+mid.xy+wind*(t*1.3);
		sun_facing=dot(normalize(vec3(-slope.x,1.,-slope.y)),to_light);
	}
	peak_in_lane=along;
}
void fragment(){
	vec4 cut=texture(woodcut,cut_uv);
	if(power<.16 || fwidth(peak_in_lane)>.85){discard;}
	float shoulder=.39+.038*sin(ridge_u*3.4)+.026*sin(ridge_u*6.1);
	if(extent>shoulder && cut.a<.48){discard;}
	float flow=sin(4.75*ridge_u+extent*1.5+.67*sin(ridge_u*2.5));
	vec3 wall=mix(indigo.rgb,prussian.rgb,satta?smoothstep(.0,.78,extent):smoothstep(.62,.66,flow));
	if(satta){wall=mix(wall,pale.rgb,.28*smoothstep(.73,.84,flow));}
	float root_foam=smoothstep(.32,.46,white_base);
	vec4 underside=texture(woodcut,vec2(cut_uv.x*.81+.309,clamp(.14+extent*1.82,.01,.992)));
	// On an already white breaker, a second cut exposes only the irregular hollow
	// below the crown, allowing the paper on the wave back to meet the paper lip.
	float cavity=(1.-underside.a)*smoothstep(.095,.17,extent)*(1.-smoothstep(.36,.50,extent));
	vec3 aerated=mix(mix(pale.rgb,reserve.rgb,.62),mix(indigo.rgb,prussian.rgb,.24),cavity);
	wall=mix(wall,aerated,root_foam);
	float cap=smoothstep(shoulder-.047,shoulder-.025,extent+.023*flow);
	vec3 ink=mix(wall,carved_ink(cut.rgb),cap);
	if(use_daylight)ink=exposed_ink(ink,sun_facing);
	ALBEDO=impression(ink,FRAGCOORD.xy);
}
