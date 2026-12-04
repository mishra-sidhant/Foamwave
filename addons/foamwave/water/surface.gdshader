shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://addons/foamwave/water/wave_vertex.gdshaderinc"
uniform sampler2D froth : repeat_enable,filter_linear_mipmap_anisotropic;
uniform bool diagnostic_foam=false;
uniform bool diagnostic_height=false;
void fragment(){
	vec2 slope=vec2(0.);
	float fresh=0., history=0., unresolved=0.;
	float footprint=max(length(dFdx(parcel)),length(dFdy(parcel)));
	for(int i=0;i<4;i++){
		vec4 band=texture(slope_field,vec3(parcel/spans[i],float(i)));
		float strength=1.-smoothstep(.10,.72,footprint/(spans[i]/64.));
		slope+=band.xy*strength;
		fresh=max(fresh,band.z*strength);
		history=1.-(1.-history)*(1.-clamp(band.w,0.,1.));
		unresolved+=(1.-strength)*.035;
	}
	vec3 impact=disturbance(world_xz);
	slope+=impact.yz;
	vec3 n=normalize(vec3(-slope.x,1.,-slope.y));
	vec2 uv=parcel*.13+vec2(.016,-.008)*ocean_time;
	vec4 pores=texture(froth,uv);
	vec2 downwind=vec2(dot(parcel,wind),dot(parcel,vec2(-wind.y,wind.x)));
	float streak=texture(froth,downwind*vec2(.020,.131)-vec2(ocean_time*.016,0.)).g;
	float clump=texture(froth,parcel*.035+pores.rg*.053).g;
	float trails=texture(froth,downwind*vec2(.026,.215)-vec2(ocean_time*.012,0.)).g;
	float old=history*(.68+.82*trails)*(.81+.32*clump);
	float density=clamp(old*.84+fresh*.89+.24*abs(impact.x),0.,1.);
	float edge=clump*.27 + streak*.23 + pores.r*.18;
	float foam=smoothstep(edge+.05,edge+.27,density);
	float lace=smoothstep(edge-.12,edge+.13,density)*pores.b;
	foam=max(foam,lace*.67);
	foam*=mix(.52,1.,pores.a);
	float distant=smoothstep(110.,930.,distance(world_xz,CAMERA_POSITION_WORLD.xz));
	foam*=1.-.56*distant;
	float scatter=smoothstep(-1.7,3.2,height)*(.45+.55*max(dot(n,normalize(vec3(-.58,.24,-.70))),0.));
	vec3 body=mix(vec3(.0032,.014,.021),vec3(.012,.066,.066),scatter*smoothstep(-.2,2.8,height));
	vec3 bubbles=mix(vec3(.17,.24,.25),vec3(.81,.87,.87),clamp(fresh*1.15+foam*.60,0.,1.));
	ALBEDO=mix(body,bubbles,foam);
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	ROUGHNESS=mix(.135+unresolved+.031*pores.r,.79,foam);
	SPECULAR=mix(.25,.11,foam);
	if(diagnostic_height){ALBEDO=vec3(0.); EMISSION=vec3(clamp((height+16.)/32.,0.,1.),.25,.75); SPECULAR=0.;}
	if(diagnostic_foam){ALBEDO=vec3(0.); EMISSION=vec3(foam); SPECULAR=0.;}
}