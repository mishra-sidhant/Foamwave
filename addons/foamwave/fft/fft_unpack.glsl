#[compute]
#version 460
/**
 * Unpacks the IFFT outputs from the modulation stage and creates
 * the output displacement and normal maps.
 */

#define TILE_SIZE   (16U)
#define NUM_SPECTRA (4U)

layout(local_size_x = TILE_SIZE, local_size_y = TILE_SIZE, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) restrict uniform image2DArray displacement_map;
layout(rgba16f, set = 0, binding = 1) restrict uniform image2DArray normal_map;

layout(r16f,set=0,binding=2) readonly uniform image2DArray previous_foam;
layout(r16f,set=0,binding=3) writeonly uniform image2DArray next_foam;

layout(std430, set = 1, binding = 0) restrict buffer FFTBuffer {
	vec2 data[]; // map_size x map_size x num_spectra x 2 * num_cascades
};

layout(push_constant) restrict readonly uniform PushConstants {
	uint cascade_index;
	float whitecap;
	float foam_grow_rate;
	float foam_decay_rate;
    float step_seconds;
    float drift_x;
    float drift_y;
};

// Note: There is an assumption that the FFT does not transpose a second time. Thus,
//       we access the FFT buffer at an offset of NUM_LAYERS*map_size*map_size
#define FFT_DATA(id, layer) (data[(id.z)*map_size*map_size*NUM_SPECTRA*2 + NUM_SPECTRA*map_size*map_size + (layer)*map_size*map_size + (id).y*map_size + (id).x])
// Read last tick's immutable R16F history. Preserve the old intermediate
// half-precision rounding before injecting fresh whitewater.
float backtrace(ivec3 id){
    ivec2 wrap=imageSize(previous_foam).xy-1;
    vec2 p=vec2(id.xy)-vec2(drift_x,drift_y);
    ivec2 i=ivec2(floor(p)); vec2 f=fract(p);
    float a=imageLoad(previous_foam,ivec3(i&wrap,id.z)).r;
    float b=imageLoad(previous_foam,ivec3((i+ivec2(1,0))&wrap,id.z)).r;
    float c=imageLoad(previous_foam,ivec3((i+ivec2(0,1))&wrap,id.z)).r;
    float d=imageLoad(previous_foam,ivec3((i+ivec2(1,1))&wrap,id.z)).r;
    float value=mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
    uint half_bits=packHalf2x16(vec2(value,0.));
    float rounded=unpackHalf2x16(half_bits).x;
    // Match the R16F storage-image conversion used by the original advection pass.
    return rounded>value?unpackHalf2x16(half_bits-1u).x:rounded;
}
void main() {
	const uint map_size = gl_NumWorkGroups.x * gl_WorkGroupSize.x;
	const ivec3 id = ivec3(gl_GlobalInvocationID.xy, cascade_index);
	// Multiplying output of inverse FFT by below factor is equivalent to ifftshift()
	const float sign_shift = -2*((id.x & 1) ^ (id.y & 1)) + 1; // Equivalent: (-1^id.x)(-1^id.y)

    vec2 fields[4];
    for(uint layer=0u;layer<4u;layer++) fields[layer]=FFT_DATA(id,layer);
    float hx = fields[0].x;
    float hy = fields[0].y;
    float hz = fields[1].x;
    float velocity=(hy*sign_shift-imageLoad(displacement_map,id).y)/max(step_seconds,.001);
    imageStore(displacement_map,id,vec4(vec3(hx,hy,hz)*sign_shift,clamp(velocity,-25.,25.)));
    float dhy_dx = fields[1].y * sign_shift;
    float dhy_dz = fields[2].x * sign_shift;
    float dhx_dx = fields[2].y * sign_shift;
    float dhz_dz = fields[3].x * sign_shift;
    float dhz_dx = fields[3].y * sign_shift;

    float jacobian = (1.0 + dhx_dx) * (1.0 + dhz_dz) - dhz_dx*dhz_dx;
    float foam_factor = -min(0, jacobian - whitecap);
    float foam = backtrace(id);
    foam *= exp(-foam_decay_rate);
    foam += (1.-foam)*foam_factor*foam_grow_rate;
    foam = clamp(foam, 0.0, 1.0);

    vec2 gradient = vec2((1.+dhz_dz)*dhy_dx-dhz_dx*dhy_dz,(1.+dhx_dx)*dhy_dz-dhz_dx*dhy_dx) / max(jacobian,0.32);
    imageStore(next_foam,id,vec4(foam));
    imageStore(normal_map, id, vec4(gradient, clamp(foam_factor*1.8,0.,1.), foam));
}
