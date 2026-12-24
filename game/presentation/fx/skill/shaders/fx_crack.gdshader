shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

#include "res://game/presentation/fx/skill/shaders/fx_common.gdshaderinc"

// Broken ground. p.w 0: one jagged fissure along +X with side branches; p.w 1: rays from the centre.
// A dark split with a hot rim that cools. p.x: width, p.y: reveal share of the life, p.z: ray count.
float jag(float x, float row) {
	return (nz(vec2(x * 1.3, row)) - 0.5) + 0.35 * (nz(vec2(x * 5.0, row + 0.37)) - 0.5);
}

void fragment() {
	float reveal = ease_out3(t / max(p.y, 0.01));
	float cool = 1.0 - smoothstep(0.12, 0.85, t);
	float d;
	float reach;
	if (p.w > 0.5) {
		vec2 q = UV * 2.0 - 1.0;
		reach = length(q);
		float turn = (atan(q.y, q.x) / TAU + 0.5) * p.z;
		float cell = mod(floor(turn), p.z);
		float off = fract(turn) - 0.5 - jag(reach * 0.7, cell * 0.173) * 0.9;
		d = abs(off) * reach * TAU / p.z / (p.x * (1.15 - reach));
		reveal *= 0.72 + 0.28 * nz(vec2(cell * 0.31, 0.5)) * 1.4;
	} else {
		reach = UV.x;
		float y = UV.y * 2.0 - 1.0;
		float mid = jag(reach * 0.8, 0.2) * 1.0;
		float taper = p.x * (1.2 - reach) * (0.6 + 0.4 * smoothstep(0.0, 0.08, reach));
		d = abs(y - mid) / taper;
		for (int i = 0; i < 5; i++) {
			float from = 0.08 + float(i) * 0.17;
			float side = mod(float(i), 2.0) * 2.0 - 1.0;
			float run = reach - from;
			float line = jag(from * 0.8, 0.2) + side * (run * 5.5 + 0.35 * jag(reach * 2.0, 0.6 + float(i) * 0.1));
			float branch = abs(y - line) / (taper * max(0.55 - run * 3.6, 0.001));
			if (run > 0.0 && run < 0.15) {
				d = min(d, branch);
			}
		}
		d += smoothstep(0.75, 1.0, abs(y)) * 4.0;
	}
	float seen = smoothstep(reveal + 0.01, reveal - 0.05, reach) * (1.0 - smoothstep(0.93, 1.0, reach));
	float split = smoothstep(1.0, 0.55, d);
	float rim = gauss(max(d - 0.75, 0.0) / 0.55);
	float aura = exp(-max(d - 0.8, 0.0) * 0.75) * smoothstep(0.0, 0.07, reach);
	float lead = smoothstep(reveal - 0.22, reveal, reach) * (1.0 - smoothstep(0.6, 1.0, t / max(p.y, 0.01)));
	float heat = (rim * (1.0 - split * 0.75) + aura * 0.28) * cool + lead * rim * 0.5;
	float fade = seen * (1.0 - smoothstep(0.7, 1.0, t));
	vec3 light = mix(edge.rgb, core.rgb, clamp(rim * cool * 0.8 + split * cool * 0.35, 0.0, 1.0)) * heat * gain;
	COLOR = vec4(light * fade, split * 0.85 * fade);
}
