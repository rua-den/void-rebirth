// Run with Node.js and ImageMagick 7: node tools/visual/pack_spitter_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const output = resolve(root, "assets/characters/spitter_part_atlas");
const source = resolve(root, "assets/review/r01/motion/spitter/atlas.png");
const sourceHash = "9ef173ed8817620541736861a15bef0fe8e8bf79b55f1caf727bebf25a200fe8";
if (createHash("sha256").update(readFileSync(source)).digest("hex") !== sourceHash) {
	throw new Error("Unexpected Spitter R01 source revision");
}

const poses = {
	"idle-a": [0, 0],
	"idle-b": [256, 0],
	"walk-c": [0, 256],
	"contact": [768, 256],
};
// Cut paths use 256px source-cell coordinates. Angles align the limb and neck
// segments with their stock local +Y axes. The head cell includes the funnel
// and leaves its original glow node available to the stock warning animation.
const cuts = `
BackThigh walk-c -31 -7 -5 0.84 | 89,163 95,163 100,166 102,171 101,177 98,181 93,185 88,185 84,183 83,179 85,175 87,169
BackCalf walk-c -66 -5 -4 0.74 | 88,179 92,180 93,184 89,188 84,189 80,188 76,190 72,194 68,194 66,191 68,186 72,182 76,181 80,182 84,182
BackFoot walk-c 0 -6 -4.58 0.66 | 63,190 69,189 73,191 73,194 79,195 82,199 82,201 78,201 74,199 71,201 67,202 63,201 61,202 58,202 59,199
FrontThigh idle-b 10 -7 -5 0.81 | 115,153 122,154 129,158 131,163 129,170 126,175 122,180 117,181 112,178 110,173 111,166 112,160
FrontCalf idle-b 23 -6 -5 0.73 | 115,175 121,174 125,178 126,184 129,189 134,193 133,197 128,198 123,194 119,189 114,184 111,180
FrontFoot idle-b 0 -6 -2.03 0.67 | 121,193 127,193 132,194 137,194 142,196 145,199 144,202 141,201 137,200 135,201 132,201 129,204 125,203 123,201 119,202 118,200
Torso idle-b 0 -16 -24 0.80 | 107,153 114,146 122,146 128,148 133,154 137,152 145,152 153,153 159,158 164,161 165,167 164,172 161,177 156,183 151,188 141,190 131,189 124,187 118,184 110,184 105,181 102,175 102,167 104,159
Gland idle-a 0 -19 -18 0.72 | 88,144 89,139 93,134 98,129 102,124 108,119 115,120 118,119 123,117 130,116 135,118 142,122 148,126 151,131 151,137 146,141 140,141 134,140 130,141 127,144 124,150 118,155 111,157 101,157 96,160 92,156 89,150
NeckSeg idle-b 145 -8 -5 0.70 | 132,149 136,144 141,144 149,143 155,146 156,150 153,154 155,159 152,166 148,173 144,175 141,173 141,169 137,166 136,161 135,157 132,155
Head idle-a 0 -16 -22 0.70 | 133,136 138,135 144,136 149,137 153,132 156,134 159,138 164,141 168,145 169,149 168,153 164,155 168,157 174,159 178,159 183,158 188,155 191,156 193,161 193,170 191,174 188,175 184,173 182,177 180,177 179,173 179,170 174,168 170,167 163,164 156,164 150,166 145,163 141,162 135,157 130,153 131,149 134,145 136,141
FrontArm contact 111 -5 -3 0.52 | 159,171 166,166 171,163 178,161 184,161 188,163 189,167 185,171 178,173 173,176 166,175 161,174
FrontFore contact 100 -5 -4 0.48 | 182,164 187,159 191,156 195,154 199,150 204,150 207,152 206,155 202,155 199,157 199,160 205,159 209,160 210,164 207,165 203,164 200,165 199,168 204,172 203,175 199,174 195,172 192,169 187,169 182,170
`.trim().split("\n");

const width = 256;
const gutter = 4;
const scratch = mkdtempSync(join(tmpdir(), "spitter-r01-"));
const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
try {
	mkdirSync(output, { recursive: true });
	for (const [name, [x, y]] of Object.entries(poses)) {
		magick(source, "-crop", `256x256+${x}+${y}`, "+repage", join(scratch, name + ".png"));
	}

	let x = gutter;
	let y = gutter;
	let rowHeight = 0;
	const layers = [];
	const entries = [];
	for (const cut of cuts) {
		const [info, points] = cut.split("|");
		const [name, pose, angle, localX, localY, scale] = info.trim().split(/\s+/);
		const cropped = join(scratch, name + ".png");
		const rotation = angle === "0" ? [] : [
			"-interpolate", "nearest-neighbor", "-filter", "Point",
			"-virtual-pixel", "transparent", "+distort", "SRT", angle,
		];
		magick(
			join(scratch, pose + ".png"),
			"(", "-size", "256x256", "xc:none", "+antialias", "-fill", "white",
			"-draw", `polygon ${points.trim()}`, ")",
			"-compose", "DstIn", "-composite", "-trim", "+repage",
			...rotation, "-trim", "+repage", `PNG32:${cropped}`,
		);
		const [w, h] = magick("identify", "-format", "%w %h", cropped).split(" ").map(Number);
		if (x + w + gutter > width) {
			x = gutter;
			y += rowHeight + gutter;
			rowHeight = 0;
		}
		layers.push(cropped, "-geometry", `+${x}+${y}`, "-compose", "Over", "-composite");
		entries.push(`"${name}": [${x}, ${y}, ${w}, ${h}, ${localX}, ${localY}, ${(w * Number(scale)).toFixed(2)}, ${(h * Number(scale)).toFixed(2)}]`);
		x += w + gutter;
		rowHeight = Math.max(rowHeight, h);
	}
	const height = y + rowHeight + gutter;
	magick("-size", `${width}x${height}`, "xc:none", ...layers, "-strip",
		"-define", "png:exclude-chunks=date,time", `PNG32:${join(output, "spitter_parts.png")}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/spitter.tscn"
bake_scale = 1
atlas_size = Vector2i(${width}, ${height})
parts = {
${entries.join(",\n")}
}
`);
} finally {
	rmSync(scratch, { recursive: true });
}
