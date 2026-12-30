// Run with Node.js and ImageMagick 7: node tools/visual/pack_swarmer_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const sourceDir = join(root, "assets/review/r01/motion/swarmer");
const source = join(sourceDir, "atlas.png");
const frames = join(sourceDir, "candidate_frames.tres");
const output = join(root, "assets/characters/swarmer_part_atlas");
for (const [path, expected] of [
	[source, "de8c993cbeae0a576cab0d3a9cb3488d8384a390c0c4877809f5dcb7a453bb39"],
	[frames, "45b9e69a8b1647609e5316fcb119ae239cebffe3cb705738b77e193e487e1c28"],
]) {
	if (createHash("sha256").update(readFileSync(path)).digest("hex") !== expected) {
		throw new Error(`Unexpected Swarmer R01 source revision: ${path}`);
	}
}

const cells = {
	"idle-b": [256, 0],
	"walk-d": [256, 256],
	"contact": [768, 256],
};

// All coordinates are in the selected 256px cell. Each row gives the exact
// EnemyPart name, source cell, source joint pivot, rotation into node local
// space (degrees clockwise), and a binary polygon. Source texels map 1:1 to
// local units. Limb shafts run along local +Y. Claw angles follow the swept
// idle and strike silhouettes. Nearby cuts share a few texels at their joints.
const cuts = `
BackThigh walk-d 126 178 -64 | 131,173 134,178 128,184 121,185 114,187 110,184 113,181 121,177 124,174
BackCalf walk-d 116 183 -44 | 115,179 121,181 119,186 113,190 109,194 105,194 102,191 105,186 110,182
BackFoot walk-d 104 199 0 | 107,188 111,191 106,197 100,203 95,203 96,200 100,193 103,190
FrontThigh idle-b 136 176 -57 | 141,171 145,175 139,181 133,183 128,186 124,183 126,179 133,174
FrontCalf idle-b 128 182 -35 | 127,180 133,181 131,185 126,190 121,195 117,195 115,192 119,187 123,183
FrontFoot idle-b 119 199 0 | 120,190 124,192 120,198 119,202 113,202 115,196 116,192
BackWing idle-b 148 166 0 | 128,146 139,146 145,150 146,155 151,156 154,160 154,165 148,166 142,161 136,158 132,154 130,152
Torso idle-b 143 183 0 | 107,176 112,170 120,168 123,161 134,158 143,159 149,162 154,169 155,175 151,180 145,183 142,188 134,190 128,188 125,184 119,185 114,182 109,183 104,179
BackArm contact 170 178 107 | 169,175 174,173 179,173 182,171 184,175 180,179 174,181 168,181
BackFore contact 181 175 106 | 179,173 184,170 187,166 192,165 196,167 194,173 189,176 183,177 180,178
BackClaw idle-b 176 174 -126 | 173,168 176,169 181,173 185,178 188,183 189,190 187,196 185,203 182,203 182,197 181,191 177,187 173,184 171,181 171,175
Head idle-b 153 164 0 | 145,151 151,154 154,158 156,158 156,154 161,155 164,159 169,162 169,168 170,172 167,173 163,171 159,171 154,169 151,167 148,164 144,161 144,155
Jaw idle-b 158 169 -3 | 155,168 162,169 167,172 169,173 168,177 165,178 162,175 158,173 155,171
FrontArm idle-b 142 169 43 | 141,168 145,168 149,172 151,177 149,179 145,177 142,174 138,173
FrontFore idle-b 148 176 -18 | 146,172 150,174 152,178 153,182 149,186 144,185 144,181 145,176
FrontClaw idle-b 147 183 -38 | 144,181 148,179 151,181 155,184 161,189 165,191 169,196 169,204 164,202 160,197 155,194 150,192 146,189 144,186
FrontWing idle-b 143 166 0 | 109,166 115,162 121,157 114,157 115,154 122,151 129,151 135,152 140,156 145,159 150,162 151,166 145,167 138,165 131,165 127,169 121,170 116,170 108,172
`.trim().split("\n");

// These legacy drawings are covered by a packed parent or lack a separate
// silhouette in R01. Keep their rig nodes/transforms when suppressing paint:
// Belly, EarBack, EarFront, Snout, Fangs, Eye, Tail1, Tail2, Stinger, WingBone.

const width = 160;
const gutter = 4;
const canvasPivot = 128;
const scratch = mkdtempSync(join(tmpdir(), "swarmer-r01-"));
const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
try {
	for (const [name, [x, y]] of Object.entries(cells)) {
		magick(source, "-crop", `256x256+${x}+${y}`, "+repage", join(scratch, name + ".png"));
	}

	let x = gutter;
	let y = gutter;
	let rowHeight = 0;
	const layers = [];
	const entries = [];
	for (const cut of cuts) {
		const [info, polygon] = cut.split("|");
		const [name, cell, pivotX, pivotY, rotation] = info.trim().split(/\s+/);
		const posed = join(scratch, name + "-posed.png");
		magick(
			join(scratch, cell + ".png"),
			"(", "-size", "256x256", "xc:none", "+antialias", "-fill", "white",
			"-draw", `polygon ${polygon.trim()}`, ")",
			"-compose", "DstIn", "-composite", "-interpolate", "nearest-neighbor",
			"-filter", "Point", "-virtual-pixel", "transparent",
			"-define", "distort:viewport=256x256+0+0",
			"-distort", "SRT", `${pivotX},${pivotY} 1 ${rotation} ${canvasPivot},${canvasPivot}`,
			`PNG32:${posed}`,
		);
		const bounds = magick(posed, "-alpha", "extract", "-format", "%@", "info:").trim();
		const crop = /^(\d+)x(\d+)\+(\d+)\+(\d+)$/.exec(bounds);
		if (crop === null || crop[1] === "0" || crop[2] === "0") {
			throw new Error(`Empty Swarmer cut: ${name}`);
		}
		const [w, h, left, top] = crop.slice(1).map(Number);
		const cropped = join(scratch, name + ".png");
		magick(posed, "-crop", bounds, "+repage", `PNG32:${cropped}`);
		if (x + w + gutter > width) {
			x = gutter;
			y += rowHeight + gutter;
			rowHeight = 0;
		}
		layers.push(cropped, "-geometry", `+${x}+${y}`, "-define", "compose:outside-overlay=false",
			"-compose", "Copy", "-composite");
		entries.push(`"${name}": [${x}, ${y}, ${w}, ${h}, ${left - canvasPivot}, ${top - canvasPivot}, ${w}, ${h}]`);
		x += w + gutter;
		rowHeight = Math.max(rowHeight, h);
	}
	const height = y + rowHeight + gutter;
	mkdirSync(output, { recursive: true });
	magick("-size", `${width}x${height}`, "xc:none", ...layers, "-strip",
		"-define", "png:exclude-chunks=date,time", `PNG32:${join(output, "swarmer_parts.png")}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/swarmer.tscn"
bake_scale = 1
atlas_size = Vector2i(${width}, ${height})
parts = {
${entries.join(",\n")}
}
`);
} finally {
	rmSync(scratch, { recursive: true });
}
