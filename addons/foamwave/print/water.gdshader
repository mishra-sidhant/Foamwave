shader_type spatial;
render_mode unshaded,world_vertex_coords,cull_disabled,fog_disabled;
#include "res://addons/foamwave/water/wave_vertex.gdshaderinc"
#include "res://addons/foamwave/print/pigment.gdshaderinc"
#include "res://addons/foamwave/print/light.gdshaderinc"
uniform float quiet_water=0.;
uniform float line_weight=1.;
uniform float foam_amount=1.;
uniform sampler2D froth : repeat_enable,filter_linear_mipmap_anisotropic;

uniform sampler2D woodcut : source_color, repeat_enable,filter_linear_mipmap_anisotropic;

uniform sampler2D foam_knots : source_color,repeat_enable,filter_linear_mipmap_anisotropic;

float edge(float level,float x){
	float width=clamp(fwidth(x)*.8,.003,.25);
	return smoothstep(level-width,level+width,x);
}
float ribbon(float phase,float width){
	float dist=abs(fract(phase+.5)-.5);
	float pixel=max(.007,fwidth(phase)*.65);
	return (1.-smoothstep(width-pixel,width+pixel,dist))*(1.-smoothstep(.24,.63,pixel));
}
// Area of one periodic ink stripe up to x. Integrating across a pixel avoids
// rapidly changing dark/light samples when distant comb lines approach one pixel.
float stripe_area(float x,float duty){
	return floor(x)*duty+min(fract(x),duty);
}
float comb_line(float phase,float width){
	width=min(width*line_weight,.46);
	float footprint=max(fwidth(phase),.001);
	float center=fract(phase)+width;
	float duty=2.*width;
	float covered=(stripe_area(center+.5*footprint,duty)-stripe_area(center-.5*footprint,duty))/footprint;
	return mix(ribbon(phase,width),clamp(covered,0.,1.),smoothstep(.08,.22,footprint))*
		(1.-smoothstep(.80,2.7,footprint));
}
void fragment(){
	vec2 side=vec2(-wind.y,wind.x);
	float range_m=distance(CAMERA_POSITION_WORLD.xz,world_xz);
	float pixel=max(length(dFdx(parcel)),length(dFdy(parcel)));
	vec4 long_wave=texture(slope_field,vec3(parcel/spans.x,0.));
	vec4 middle=texture(slope_field,vec3(parcel/spans.y,1.));
	vec4 chop=texture(slope_field,vec3(parcel/spans.z,2.));
	vec3 impulse=disturbance(world_xz);
	vec2 grade=long_wave.xy+middle.xy*.88+chop.xy*.38*(1.-smoothstep(.12,.98,pixel))+impulse.yz;
	float tilt=dot(grade,wind);
	float across=dot(grade,side);
	float fold=max(long_wave.z,middle.z*.91);
	float white=max(fold,chop.z*.72);
	float wake=1.-(1.-long_wave.w)*(1.-middle.w)*(1.-.68*chop.w);
	vec2 uv=vec2(dot(parcel,side),dot(parcel,wind));
	vec2 sweep=vec2(dot(world_xz-parcel,side),dot(world_xz-parcel,wind));
	float grain=texture(froth,parcel*.026).g;
	float cloud=textureLod(froth,vec2(uv.x*.032,uv.y*.078)+sweep*.012,3.).g;
	float face=tilt*2.7+height*.127+.38*across;
	// Curved incisions follow the transverse drift and height of each moving parcel.
	float warp=.50+.23*sin(uv.y*.25+uv.x*.17)+.19*sin(uv.x*.22-uv.y*.16);
	float brush=uv.x*.50 + 1.05*sweep.x + .36*sweep.y + .43*height
		+ .95*sin(uv.y*.23+uv.x*.14) + .53*sin(uv.x*.31-uv.y*.24) + 1.25*warp;
	float window=sin(uv.y*.44+uv.x*.24+height*.8)*.29+across*1.68+face*.61;
	float drift=.35+.65*sin(uv.y*.31+1.24*sin(brush*.79)+warp*2.1);
	vec3 ink;
	float cuts=0.;
	if(!satta){
		float broad=edge(.10,face+.09*(grain-.5));
		ink=mix(indigo.rgb,prussian.rgb,broad);
		float wide=ribbon(brush*.61,clamp(.092+.19*window+.10*drift,-.08,.29));
		ink=mix(ink,prussian.rgb,wide*(1.-broad)*smoothstep(-.26,.08,drift+window));
		float back=edge(.46,face+.075*sin(uv.x*.45)+.09*(cloud-.5));
		ink=mix(ink,pale.rgb,back);
		float cut=ribbon(brush*.61+.12,clamp(.043+.20*window,.002,.29));
		ink=mix(ink,pale.rgb,cut*smoothstep(.06,.48,face+.3*across));
		ink=mix(ink,reserve.rgb,edge(.67,face+.10*cloud));
	} else {
		// In sheltered water the far-bank blue wash shows through the widely spaced ripples.
		float grad=smoothstep(-.52,.71,face+.12*grain);
		ink=mix(indigo.rgb,prussian.rgb,mix(grad,.65+.28*grad,quiet_water));
		ink=mix(ink,pale.rgb,smoothstep(.44,.95,face)*.85);
		float comb=brush*2.63+.33*sin(brush*4.2+uv.y*.53)+.11*sweep.y;
		float dark=comb_line(comb,clamp(.12-.12*window,.022,.19));
		float midtone=(.34+.66*smoothstep(-.55,-.02,face))*(1.-smoothstep(.59,.99,face));
		ink=mix(ink,indigo.rgb,dark*midtone*.79*(1.-.62*quiet_water));
		float light=comb_line(brush*1.81+.29,clamp(.067+.16*window,.004,.18));
		cuts=light;
		float length_mask=smoothstep(-.47,.26,window+drift*.49);
		ink=mix(ink,mix(prussian.rgb,pale.rgb,.52),light*(1.-.38*quiet_water)*(.23+.54*smoothstep(-.49,.26,face))*length_mask);
		if(quiet_water>0.){
			// Short horizontal incisions follow the small wind-sea ridges in the bay.
			float ripples=uv.x*1.31+uv.y*.28+.32*sin(uv.y*.63)+.14*sin(uv.y*1.27+uv.x*.18)
				+1.25*sweep.x+1.42*height+middle.x*1.27+chop.y*.93;
			float row=floor(ripples+.5);
			float start=fract(sin(mod(row,247.)*31.71)*1571.83);
			float dash=.5+.30*cos(uv.y*2.19+start*6.28)+.20*sin(uv.y*.79-start*4.6+uv.x*.20);
			float flow_gate=smoothstep(-.055,.082,dot(middle.xy+chop.xy,wind));
			float gaps=smoothstep(.57,.89,dash)*(.22+.78*flow_gate);
			float wash_depth=.12+.15*smoothstep(6.,135.,range_m)+.18*smoothstep(-.12,.13,tilt);
			vec3 wash=mix(prussian.rgb,pale.rgb,clamp(wash_depth+tilt*.79+height*.13+.038*(grain-.5),.05,.55));
			float stroke=comb_line(ripples,.033)*gaps;
			wash=mix(wash,indigo.rgb,stroke*.33);
			wash=mix(wash,pale.rgb,comb_line(ripples+.16,.027)*gaps*.26);
			ink=mix(ink,wash,quiet_water);
		}
	}

	// New whitewater stays broad. Transported whitewater opens into islands and holes.
	float old=wake*(.64+.57*cloud);
	float mass=white*.92+old*.87+.30*abs(impulse.x)+.08*max(0.,tilt);
	float bubbles=texture(froth,uv*vec2(.21,.29)+sweep*.035).g;
	float stipple=texture(froth,uv*vec2(.43,.34)).r;
	float rim=mass + .043*(bubbles-.5)+.065*(grain-.5);
	if(satta){
		// A small, newly compressed patch has little neighboring foam history.
		// Let broken flecks print first; sustained aeration can hold solid paper.
		float young=(1.-smoothstep(.32,.52,wake))*(1.-smoothstep(.34,.55,white));
		float pores=.17+.23*(1.-smoothstep(.43,.64,bubbles))+.11*(1.-stipple);
		rim-=young*pores;
	}
	float level=satta?.46/foam_amount:.42;
	float outline=edge(level-.019*(satta?line_weight:1.),rim);
	float under=edge(level,rim);
	float white_paper=edge(level+.068,rim+.040*(cloud-.5));
	ink=mix(ink,key_ink.rgb,outline*.91);
	ink=mix(ink,pale.rgb,under);
	ink=mix(ink,reserve.rgb,white_paper);
	// Wrap the same carving onto the irregular edge of residual foam. The ink follows
	// an isoline of the moving foam field as the foam area grows and drains away.
	float along_cut=uv.x/(satta?5.7*crest_spacing:9.8)+.072*uv.y+.077*sweep.x+.082*height;
	float band=(rim-level)/(satta?.18:.21)+.78;
	vec2 cut_coords=vec2(along_cut,clamp(band,.003,.994));
	vec2 cut_dx=dFdx(cut_coords),cut_dy=dFdy(cut_coords);
	float lower=smoothstep(-.05,.12,band);
	float upper=1.-smoothstep(.77,1.12,band);
	float carving_weight=lower*upper*(1.-smoothstep(.16,.77,pixel));
	if(satta)carving_weight*=smoothstep(1.8,4.8,range_m);
	if(carving_weight>0.){
		vec4 carving=textureGrad(woodcut,cut_coords,cut_dx,cut_dy);
		ink=mix(ink,carved_ink(carving.rgb),carving.a*carving_weight);
	}
	vec2 foam_flow=vec2(uv.x*.154,uv.y*.129)+sweep*vec2(.09,.085)+height*vec2(-.052,.063);
	foam_flow+=.067*vec2(sin(uv.y*.58+uv.x*.22),cos(uv.y*.31-uv.x*.47));
	vec2 knot_uv=foam_flow*(satta?1.82:1.);
	vec2 knot_dx=dFdx(knot_uv),knot_dy=dFdy(knot_uv);
	float wet=smoothstep(level+.039,level+.16,rim)*(1.-smoothstep(.05,.37,pixel));
	if(wet>0.){
		vec4 knot=textureGrad(foam_knots,knot_uv,knot_dx,knot_dy);
		vec3 knot_ink=satta?mix(key_ink.rgb,pale.rgb,smoothstep(.15,.45,knot.g)):knot.rgb;
		ink=mix(ink,knot_ink,knot.a*wet*(satta?.61:.93));
	}
	float seeds=edge(.76,stipple+.12*bubbles)*smoothstep(level-.19,level-.04,rim)*(1.-under);
	ink=mix(ink,reserve.rgb,seeds*.91*(1.-smoothstep(.12,.64,pixel)));
	float horizon=smoothstep(85.,900.,range_m);
	vec3 offshore=mix(prussian.rgb,pale.rgb,satta?.37:.17);
	ink=mix(ink,offshore,horizon*(satta?.80:.53));
	if(use_daylight){
		vec3 normal_world=normalize(vec3(-grade.x,1.,-grade.y));
		vec3 view_world=normalize(CAMERA_POSITION_WORLD-vec3(world_xz.x,height,world_xz.y));
		float facing=dot(normal_world,to_light);
		ink=exposed_ink(ink,facing);
		// The facets that reflect the source into the eye travel with the FFT.
		vec2 facet_grade=grade+chop.xy*.55*(1.-smoothstep(.08,.50,pixel));
		vec3 facet=normalize(vec3(-facet_grade.x,1.,-facet_grade.y));
		float alignment=dot(reflect(-to_light,facet),view_world);
		float footprint=min(.035,fwidth(alignment));
		float sheen=smoothstep(.967-footprint,.995+footprint,alignment);
		float gleam=smoothstep(.987-footprint,.998+footprint,alignment);
		// Split the reflecting lobe into the same curved incisions as the key block.
		// The footprint fades the fine marks into their average at the horizon.
		float dab=smoothstep(.39,.59,bubbles+.17*(stipple-.5));
		float fleck=smoothstep(.56,.70,stipple+.20*(bubbles-.5));
		float broken=(.045+.77*cuts+.18*fleck)*dab;
		broken=mix(broken,.27,smoothstep(.14,.52,pixel));
		float water_window=(1.-.94*under)*(1.-.58*horizon);
		ink=mix(ink,glint_pigment.rgb,glint_strength*water_window*(.042*sheen+.958*gleam*broken));
	}
	ALBEDO=impression(ink,FRAGCOORD.xy);
}
