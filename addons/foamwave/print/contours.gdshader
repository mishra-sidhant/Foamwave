shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,depth_test_disabled,fog_disabled;
uniform sampler2D scene_depth : hint_depth_texture,repeat_disable,filter_nearest;
uniform vec4 ink : source_color=vec4(.126,.231,.294,1.);
uniform float line_weight=1.;
float eye_depth(vec2 uv,mat4 inv_projection){
	float d=textureLod(scene_depth,uv,0.).r;
	return 1./max(.00001,inv_projection[2].w*d+inv_projection[3].w);
}
void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}
void fragment(){
	vec2 pixel=vec2(1.20*line_weight)/VIEWPORT_SIZE;
	float mid=eye_depth(SCREEN_UV,INV_PROJECTION_MATRIX);
	float remote=max(max(eye_depth(SCREEN_UV+vec2(pixel.x,0.),INV_PROJECTION_MATRIX),
		eye_depth(SCREEN_UV-vec2(pixel.x,0.),INV_PROJECTION_MATRIX)),
		max(eye_depth(SCREEN_UV+vec2(0.,pixel.y),INV_PROJECTION_MATRIX),
		eye_depth(SCREEN_UV-vec2(0.,pixel.y),INV_PROJECTION_MATRIX)));
	float cut=smoothstep(.052,.26,(remote-mid)/max(2.,mid));
	ALBEDO=ink.rgb;
	ALPHA=cut*(1.-smoothstep(65.,360.,mid))*.79;
}
