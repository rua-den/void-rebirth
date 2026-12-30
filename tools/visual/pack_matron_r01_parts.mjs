// Run with Node.js and ImageMagick 7: node tools/visual/pack_matron_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const output = resolve(root, "assets/characters/matron_part_atlas");
const source = resolve(root, "assets/review/r01/motion/mire_matron/atlas.png");
const sourceHash = "3474ba30d187d67d87c67dfd72c703eb175ecaa01030885aab6e125fdda9d2ca";
if (createHash("sha256").update(readFileSync(source)).digest("hex") !== sourceHash) {
	throw new Error("Unexpected Mire Matron R01 source revision");
}

const poses = {
	"idle-b": [384, 0],
	"walk-c": [0, 384],
	"load": [768, 384],
	"contact": [1152, 384],
	"windup": [0, 1152],
};
// Cut paths use 384px source-cell coordinates. Angles align the leg segments
// to local +Y. The dark, drained contact carapace sits under separate original
// sac paint, so the five stock sac joints can still swell and drain.
const cuts = `
Stub0 load -39 -8 -14 0.88 | 142,253 149,255 144,260 134,264 129,268 122,277 116,289 109,296 106,294 110,284 113,278 119,271 126,264 134,258
Stub2 idle-b 40 -12 -14 0.68 | 245,235 251,238 259,242 263,247 269,257 272,267 275,278 276,290 276,300 273,301 271,294 269,285 266,275 262,268 256,260 250,253 247,247 243,240
BackThigh walk-c -34 -10 -5 0.76 | 169,248 174,244 180,243 186,244 191,243 194,246 190,250 184,254 178,254 174,258 169,263 165,263 164,258
BackCalf walk-c -17 -8 -6 0.76 | 171,252 176,254 179,258 176,262 172,269 169,275 167,282 163,284 159,281 160,273 162,268 162,260 168,257
BackFoot walk-c 0 -8 -13.60 0.80 | 165,276 169,277 168,284 166,291 167,296 169,301 167,303 164,301 161,296 159,291 160,284 161,279
FrontThigh walk-c 54 -11 -7 0.79 | 231,232 235,231 246,236 247,241 250,245 253,249 252,255 248,256 246,252 241,248 237,247 231,250 227,247 229,243
FrontCalf walk-c 37 -10 -7 0.75 | 254,250 261,254 266,262 269,268 273,274 274,282 271,287 268,282 264,278 260,271 255,267 250,262 250,258
FrontFoot walk-c 0 -7 -17.20 0.90 | 271,274 275,275 278,279 280,286 282,294 283,300 282,302 280,300 278,295 277,290 274,285 272,282
Torso contact 0 -31 -57 1.14 | 204,217 210,213 216,213 221,212 229,205 234,208 231,215 228,221 229,226 225,231 218,233 215,238 209,241 208,248 207,257 207,267 202,273 199,281 194,287 184,290 179,287 183,279 187,269 191,260 194,247 189,245 181,249 175,253 168,252 162,249 156,245 159,238 167,235 176,233 182,232 188,232 194,231 199,226
Hump contact 0 -82 -66 1.88 | 123,230 130,225 141,222 154,221 164,220 175,222 181,225 186,230 183,233 176,236 170,238 164,240 159,244 152,246 147,244 143,245 139,248 134,246 129,245 122,250 117,247 117,242 119,237
Belly contact 0 -71 -30 1.93 | 128,232 136,228 148,226 159,227 168,229 176,231 179,236 174,239 169,242 163,246 152,250 145,251 137,249 132,246 126,244 125,240
Sac0 idle-b 0 -13 -14 1.15 | 149,222 154,220 159,219 163,223 165,228 164,233 162,238 157,242 153,243 147,241 144,237 144,232 146,226
Sac1 windup 0 -16 -17 1.33 | 151,265 156,263 163,262 169,264 173,268 173,274 171,279 167,283 161,284 156,281 151,277 148,272 148,268
Sac2 idle-b 0 -12 -10 1.48 | 167,224 171,221 176,222 180,225 181,229 179,232 174,233 169,232 166,229
Sac3 load 0 -10 -22 1.79 | 141,234 144,232 146,234 145,238 142,241 139,242 138,239
Sac4 idle-b 0 -15 -9 1.47 | 184,222 189,221 191,223 193,226 193,229 190,230 187,229 184,227 183,224
Skull idle-b 0 -47 -48 1.13 | 159,175 180,172 188,176 190,170 205,173 216,178 223,185 226,193 226,199 222,200 218,199 213,201 209,207 204,207 200,204 192,203 183,206 174,205 166,203 157,201 155,194
JawBone contact 0 -7 -19 1.12 | 220,214 228,211 234,209 242,208 247,209 251,212 252,216 254,221 251,222 247,220 243,217 238,218 233,221 228,226 224,226 221,221
`.trim().split("\n");

const width = 384;
const gutter = 4;
const scratch = mkdtempSync(join(tmpdir(), "matron-r01-"));
const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
try {
	mkdirSync(output, { recursive: true });
	for (const [name, [x, y]] of Object.entries(poses)) {
		magick(source, "-crop", `384x384+${x}+${y}`, "+repage", join(scratch, name + ".png"));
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
			"(", "-size", "384x384", "xc:none", "+antialias", "-fill", "white",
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
		"-define", "png:exclude-chunks=date,time", `PNG32:${join(output, "matron_parts.png")}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/matron.tscn"
bake_scale = 1
atlas_size = Vector2i(${width}, ${height})
parts = {
${entries.join(",\n")}
}
`);
} finally {
	rmSync(scratch, { recursive: true });
}
