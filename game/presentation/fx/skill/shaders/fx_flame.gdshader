shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

#include "res://game/presentation/fx/skill/shaders/fx_common.gdshaderinc"

// Flames licking up around a body. The quad stands on the feet. p.x: how clear the middle stays,
// p.y: rise speed, p.z: tongue contrast, p.w: 1 keeps burning to the end of its life.
void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float n = nz(vec2(q.x * 0.35, q.y * 0.45 - clock * 0.55 * p.y));
	float n2 = nz(vec2(q.x * 0.9 + 0.3, q.y * 0.9 - clock * 1.05 * p.y));
	float f = n * 0.6 + n2 * 0.4;
	float shape = 0.80 * (1.0 - pow(q.y, 1.7)) + 0.12;
	float e = abs(q.x) / shape;
	float body = smoothstep(1.05, 0.45, e + (0.52 - f) * p.z * (0.6 + 1.4 * q.y));
	float top = smoothstep(1.0, 0.45, q.y + (0.5 - f) * 1.1);
	float foot = smoothstep(0.0, 0.10, q.y);
	float clear = mix(1.0, 0.10 + 0.90 * smoothstep(0.30, 0.85, e), p.x);
	float cover = body * top * foot * clear * (0.35 + f);
	float show = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(mix(0.4, 0.9, p.w), 1.0, t));
	float side = 1.0 - smoothstep(0.85, 1.0, abs(q.x));
	COLOR = lit(smoothstep(0.55, 0.85, f) * (1.0 - q.y * 0.6), cover * show * side);
}
