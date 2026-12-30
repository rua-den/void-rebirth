// Run with Node.js and ImageMagick 7: node tools/visual/pack_shieldbearer_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const output = resolve(root, "assets/characters/shieldbearer_part_atlas");
const motion = resolve(root, "assets/review/r01/motion");
const sources = {
	body: [join(motion, "shieldbearer/atlas.png"), "4899aa919f7a49a956d63d703844298a812c89825079e95242cb79ea5e6b4925"],
	shield: [join(motion, "equipment/shieldbearer-shield.png"), "15104fc1b3c584e49a7cce41e5606714df11a0f8ef4ac389922889ada5a85a86"],
	pole: [join(motion, "equipment/shieldbearer-pole.png"), "66eeff1f75abb1f88d59f54a16f8a3084756e68945eaa420998764a9c22f717f"],
};
for (const [file, hash] of Object.values(sources)) {
	if (createHash("sha256").update(readFileSync(file)).digest("hex") !== hash) {
		throw new Error("Unexpected Shieldbearer R01 source revision: " + file);
	}
}

const poses = {
	"idle-b": [384, 0],
	"walk-a": [768, 0],
	"load": [768, 384],
	"contact": [1152, 384],
};
// Body cuts use 384px source-cell coordinates. The detached shield and pole
// use the original separate R01 props. The angles align each limb or haft to
// local +Y, and the local rectangle starts at (x, y).
const cuts = `
Slab shield 0 -13 -39 0.154 |
Haft pole -83 -5 -23 0.103 |
BackThigh walk-a -29 -10 -6 1.01 | 176,264 182,264 188,268 187,274 182,279 178,281 177,286 172,289 166,286 167,280 172,274 174,270
BackCalf walk-a -31 -9 -2 1.20 | 167,281 172,283 176,288 173,292 169,294 168,298 164,300 160,297 158,293 160,288 163,287
BackFoot walk-a 0 -7 -6.76 0.98 | 159,292 163,291 168,294 171,297 171,299 172,301 168,302 159,302 158,301 158,297
FrontThigh walk-a -3 -9 -6 1.06 | 201,266 208,267 212,270 214,274 216,279 214,283 208,284 203,282 199,279 197,274 199,269
FrontCalf walk-a -9 -9 -6 1.07 | 202,279 207,277 213,279 215,284 213,288 213,292 215,295 212,299 206,299 202,297 200,291 199,286
FrontFoot idle-b 0 -8 -3.80 0.88 | 204,293 208,293 211,295 213,298 217,298 220,301 220,303 201,303 201,300 202,296
Torso load 0 -18 -34 1.16 | 177,242 181,240 185,242 189,241 194,244 198,245 201,250 202,256 200,261 199,265 196,268 190,268 188,267 181,266 176,265 172,261 171,256 172,251 173,247
Tabard idle-b 0 -6 -3 0.78 | 194,264 200,266 206,265 206,272 205,279 205,284 203,291 200,296 197,300 196,294 196,289 191,295 190,291 190,286 190,281 191,276 191,270
BackArm idle-b -21 -10 -5 1.10 | 162,240 168,240 175,241 181,244 183,248 181,252 179,256 175,257 171,258 167,260 162,259 158,256 158,252 159,248
BackFore idle-b 2 -8 -4 0.95 | 160,255 165,254 170,255 173,258 173,262 171,265 172,268 175,271 173,274 170,273 169,271 166,272 166,275 168,278 164,280 161,278 159,275 158,271 158,265 159,261
Pauldron idle-b 0 -17 -12 0.96 | 172,226 179,226 184,228 189,231 190,235 188,241 186,245 183,248 178,245 174,242 169,241 164,242 159,243 159,241 161,238 166,234 165,232 168,230
Head idle-b 0 -16 -16 0.97 | 172,218 179,217 184,216 190,211 197,215 201,219 204,224 205,229 205,233 203,238 199,239 194,238 190,235 187,231 185,229 181,227 176,226 173,225
ShieldArm contact 94 -10 -5 0.88 | 213,251 218,250 222,246 226,246 231,245 235,245 239,246 242,244 245,240 250,239 252,240 251,243 248,245 252,245 255,247 255,250 252,250 248,249 247,252 250,254 252,258 249,260 246,257 244,255 243,259 240,260 236,258 232,259 228,259 226,257 222,259 218,257 214,258
`.trim().split("\n");

const width = 384;
const gutter = 4;
const scratch = mkdtempSync(join(tmpdir(), "shieldbearer-r01-"));
const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
try {
	mkdirSync(output, { recursive: true });
	for (const [name, [x, y]] of Object.entries(poses)) {
		magick(sources.body[0], "-crop", `384x384+${x}+${y}`, "+repage", join(scratch, name + ".png"));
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
		const bodyCut = pose in poses;
		const input = bodyCut ? join(scratch, pose + ".png") : sources[pose][0];
		const mask = bodyCut ? [
			"(", "-size", "384x384", "xc:none", "+antialias", "-fill", "white",
			"-draw", `polygon ${points.trim()}`, ")",
			"-compose", "DstIn", "-composite",
		] : [];
		magick(input, ...mask, "-trim", "+repage", ...rotation, "-trim", "+repage", `PNG32:${cropped}`);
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
		"-define", "png:exclude-chunks=date,time", `PNG32:${join(output, "shieldbearer_parts.png")}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/shieldbearer.tscn"
bake_scale = 1
atlas_size = Vector2i(${width}, ${height})
parts = {
${entries.join(",\n")}
}
`);
} finally {
	rmSync(scratch, { recursive: true });
}
