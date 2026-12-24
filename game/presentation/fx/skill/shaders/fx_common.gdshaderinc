// Shared inputs of every skill effect quad. `t` is the life of the piece (0..1), `clock` its age in
// seconds of presentation time; both come from simulation ticks, never from TIME, so an effect
// freezes with the simulation. Output is premultiplied: `solid` 0 adds light, 1 also covers.
uniform float t = 0.0;
uniform float clock = 0.0;
uniform float seed = 0.0;
uniform vec4 core : source_color = vec4(1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform vec4 p = vec4(0.0);
uniform float gain = 1.0;
uniform float solid = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear;

float sq(float x) {
	return x * x;
}

float gauss(float x) {
	return exp(-x * x);
}

float nz(vec2 at) {
	return texture(noise_tex, at + vec2(seed, seed * 1.7)).r;
}

float ease_out3(float x) {
	float u = 1.0 - clamp(x, 0.0, 1.0);
	return 1.0 - u * u * u;
}

vec4 lit(float heat, float cover) {
	float c = clamp(cover, 0.0, 1.0);
	return vec4(mix(edge.rgb, core.rgb, clamp(heat, 0.0, 1.0)) * c * gain, c * solid * min(gain, 1.0));
}
