shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

#include "res://game/presentation/fx/skill/shaders/fx_common.gdshaderinc"

// Claw tears: p.x parallel gouges ripped along +X, dark inside with a burning lip. p.y: spacing,
// p.z: width, p.w: bow of the tear.
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float draw = ease_out3(t / 0.28);
	float cool = 1.0 - smoothstep(0.25, 1.0, t);
	float split = 0.0;
	float lip = 0.0;
	for (int i = 0; i < 4; i++) {
		if (float(i) >= p.x) {
			break;
		}
		float k = float(i) - (p.x - 1.0) * 0.5;
		float lag = abs(k) * 0.09;
		float x = q.x - k * 0.06;
		float taper = sqrt(max(1.0 - sq(x / (0.92 - abs(k) * 0.07)), 0.0));
		float w = p.z * taper * (0.55 + 0.45 * smoothstep(-0.9, 0.5, x)) * (1.0 - 0.5 * smoothstep(0.4, 1.0, t));
		float y = q.y - k * p.y - p.w * (1.0 - x * x) + (nz(vec2(x * 0.8, float(i) * 0.21)) - 0.5) * 0.05;
		float seen = smoothstep(0.02, -0.06, x - (draw * 2.05 - 1.0 - lag)) * step(0.01, taper);
		float d = abs(y) / max(w, 0.003);
		split = max(split, smoothstep(0.62, 0.35, d) * seen);
		lip = max(lip, (gauss((d - 0.7) / 0.35) + 0.30 * exp(-d * 0.55) * taper) * seen);
	}
	float fade = 1.0 - smoothstep(0.55, 1.0, t);
	vec3 light = mix(edge.rgb, core.rgb, clamp(lip * cool, 0.0, 1.0)) * lip * (0.35 + 0.65 * cool) * gain;
	COLOR = vec4(light * fade, split * 0.75 * fade * solid);
}
