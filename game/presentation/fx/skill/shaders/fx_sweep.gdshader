shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

#include "res://game/presentation/fx/skill/shaders/fx_common.gdshaderinc"

// One great crescent cut sweeping from -p.x to +p.x radians around +X. p.y: thickness, p.z: outer
// radius, p.w: direction of the sweep (1 or -1).
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	q.y *= p.w;
	float r = length(q);
	float a = atan(q.y, q.x);
	float head = mix(-p.x, p.x, ease_out3(t / 0.35));
	float back = mix(-p.x, p.x, smoothstep(0.25, 1.0, t));
	float along = clamp((a - back) / max(head - back, 0.001), 0.0, 1.0);
	float within = smoothstep(back - 0.02, back + 0.12, a) * smoothstep(head + 0.02, head - 0.03, a);
	float curve = pow(max(sin(PI * clamp((a + p.x) / (2.0 * p.x), 0.0, 1.0)), 0.0), 0.6);
	float thick = p.y * curve * (1.0 - 0.45 * t);
	float n = nz(vec2(r * 3.0, a * 0.22));
	float inside = (p.z - r) / max(thick, 0.002);
	float body = smoothstep(0.0, 0.06, inside) * (1.0 - smoothstep(0.3 + 0.5 * n, 1.0, inside));
	float rim = gauss((inside - 0.09) / 0.09) * curve;
	float tear = mix(1.0, smoothstep(0.35, 0.6, n), smoothstep(0.1, 0.7, t));
	float fade = 1.0 - smoothstep(0.55, 1.0, t);
	COLOR = lit(rim * 1.1 + along * 0.25, (rim + body * tear * (0.35 + 0.6 * along)) * within * fade);
}
