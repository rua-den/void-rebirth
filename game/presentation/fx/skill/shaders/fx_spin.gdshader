shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

#include "res://game/presentation/fx/skill/shaders/fx_common.gdshaderinc"

// Spinning blades: `p.x` crescents chasing each other on one tilted ring. p.y: tail share of the gap,
// p.z: turns per second, p.w: 0 whole ring, 1 near half only (drawn over the bodies).
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x) / TAU;
	float u = fract(p.x * (a - clock * p.z));
	float tail = smoothstep(1.0 - p.y, 1.0, u);
	float n = nz(vec2(r * 2.2, u * 0.25));
	float outer = 0.93 - 0.05 * (1.0 - tail);
	float thick = 0.30 * tail * tail + 0.02;
	float inside = (outer - r) / thick;
	float blade = smoothstep(0.0, 0.05, inside) * (1.0 - smoothstep(0.25, 1.0, inside)) * tail;
	float rim = gauss((r - outer + 0.012) / 0.014) * tail;
	float streaks = smoothstep(0.42, 0.62, n) * smoothstep(0.0, 0.3, inside) * (1.0 - smoothstep(0.6, 2.4, inside)) * tail;
	float show = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.78, 1.0, t));
	show *= mix(1.0, smoothstep(-0.05, 0.12, q.y), p.w);
	COLOR = lit(rim + blade * tail * 0.6, (rim + blade * 0.8 + streaks * 0.35) * show);
}
