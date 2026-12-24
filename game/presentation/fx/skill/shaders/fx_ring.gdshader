shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

#include "res://game/presentation/fx/skill/shaders/fx_common.gdshaderinc"

// Shock ring: a sharp broken front with a wispy wake. p: band, break-up, inner haze, first radius.
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x) / TAU;
	float n = nz(vec2(a * 3.0, r * 0.6 - t * 0.4));
	float n2 = nz(vec2(a * 9.0, r * 0.8 + t * 0.3));
	float at = mix(p.w, 0.9, ease_out3(t));
	float w = p.x * (1.0 - 0.55 * t);
	float d = r - at - (n - 0.5) * p.x * 0.7;
	float wake = smoothstep(w * 0.6, 0.0, d) * smoothstep(-w * (2.0 + 5.0 * n2), 0.0, d);
	wake *= mix(1.0, smoothstep(0.38, 0.62, n2), p.y);
	float front = gauss(d / (w * 0.16));
	float haze = p.z * smoothstep(at, at * 0.2, r) * (0.4 + n) * (1.0 - t);
	float fade = (1.0 - smoothstep(0.4, 1.0, t)) * smoothstep(1.0, 0.93, r);
	COLOR = lit(front + wake * 0.35, (front * 0.9 + wake * 0.42 + haze) * fade);
}
