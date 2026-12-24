shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

#include "res://game/presentation/fx/skill/shaders/fx_common.gdshaderinc"

// Rising column of streaming light standing on the bottom of the quad. p.x: half width, p.y: rise
// speed, p.z: hollow middle.
void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float grow = ease_out3(t / 0.3);
	float w = p.x * (1.0 - 0.6 * smoothstep(0.35, 1.0, t));
	float n = nz(vec2(q.x * 0.8, q.y * 0.35 - clock * p.y));
	float d = abs(q.x + (n - 0.5) * 0.12) / max(w, 0.01);
	float body = exp(-d * d * 1.6);
	float shell = gauss((d - 0.85) / 0.22);
	float cover = mix(body, shell + body * 0.25, p.z) * (0.45 + 0.9 * smoothstep(0.35, 0.7, n));
	float tall = smoothstep(grow * 0.95, grow * 0.3, q.y + (n - 0.5) * 0.35) * smoothstep(1.0, 0.7, q.y) * smoothstep(0.0, 0.03, q.y);
	float fade = 1.0 - smoothstep(0.4, 1.0, t);
	COLOR = lit(body * 0.6 + n * 0.3, cover * tall * fade);
}
