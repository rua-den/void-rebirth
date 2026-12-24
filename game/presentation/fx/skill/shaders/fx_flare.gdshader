shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

#include "res://game/presentation/fx/skill/shaders/fx_common.gdshaderinc"

// Impact flare: a soft core and uneven rays. p.x: ray count, p.y: ray length, p.z: core size.
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x) / TAU + 0.5;
	float cell = mod(floor(a * p.x), p.x);
	float len = p.y * (0.45 + 1.1 * nz(vec2(cell * 0.171, 0.9))) * (0.55 + 0.45 * ease_out3(t / 0.4));
	float off = abs(fract(a * p.x) - 0.5) * 2.0;
	float ray = smoothstep(1.0 - 0.75 * r / max(len, 0.01), 0.0, off) * smoothstep(len, len * 0.2, r);
	float hub = gauss(r / max(p.z * (1.0 - 0.5 * t), 0.01));
	float open = smoothstep(t * len * 1.1 - 0.12, t * len * 1.1 + 0.08, r + 0.001);
	float fade = pow(1.0 - t, 1.6) * smoothstep(1.0, 0.8, r);
	COLOR = lit(hub + ray * 0.45, (hub * 0.9 + ray * open * 0.85) * fade);
}
