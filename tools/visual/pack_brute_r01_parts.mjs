// Run with Node.js and ImageMagick 7: node tools/visual/pack_brute_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const output = resolve(root, "assets/characters/brute_part_atlas");
const source = resolve(root, "assets/review/r01/motion/brute/atlas.png");
const sourceHash = "7edcf1336f9243983a3c07d247afaf9168362b9c736fb57843ca11a963066640";
if (createHash("sha256").update(readFileSync(source)).digest("hex") !== sourceHash) {
	throw new Error("Unexpected Brute R01 source revision");
}

const poses = {
	"idle-b": [384, 0],
	"walk-c": [0, 384],
	"load": [768, 384],
	"contact": [1152, 384],
};
// Cut paths use 384px source-cell coordinates. Angles align the source
// segment with the rig node's local +Y. The local rectangle starts at (x, y).
// The far-side arm carries the source pauldron. The lead arm uses the
// contact cell's fist so the painted striking face remains visible.
const cuts = `
BackThigh walk-c -54 -12 -6 0.86 | 170,248 175,247 185,249 194,254 193,265 187,271 177,277 169,280 159,279 153,272 157,264 162,260
BackCalf walk-c -53 -9 -7 0.78 | 166,266 171,270 168,277 160,282 154,283 147,286 141,292 133,294 129,290 133,283 137,276 146,270 154,272
BackFoot walk-c 0 -10 -7.40 0.90 | 132,288 139,287 147,293 155,295 159,301 155,302 130,302 129,298
FrontThigh walk-c 56 -11 -6 0.91 | 190,253 197,251 207,253 216,258 222,264 228,269 226,275 219,278 211,276 204,271 196,269 188,265
FrontCalf walk-c 15 -13 -7 1.02 | 213,266 221,266 228,271 229,277 226,282 227,290 223,295 215,295 213,290 207,286 207,280 210,275
FrontFoot walk-c 0 -10 -3.78 0.77 | 214,289 220,289 226,291 232,293 239,293 246,295 253,300 254,302 212,302 213,296
Torso load 0 -36 -62 1.03 | 180,206 191,199 203,199 214,202 220,207 231,209 237,218 237,228 232,236 224,245 221,251 215,256 207,259 202,263 192,265 182,265 178,261 170,258 166,250 166,239 163,230 165,222 172,216
Head idle-b 0 -30 -20 0.91 | 193,173 197,171 204,172 200,163 209,165 220,170 225,171 232,173 238,174 244,178 248,183 249,190 250,195 247,202 242,201 235,199 230,203 224,205 215,204 208,200 204,194 202,188 197,182
BackArm idle-b -47 -20 -18 0.74 | 149,200 152,192 159,184 166,181 174,181 183,175 188,176 196,183 203,190 207,200 206,208 201,214 194,218 191,222 182,230 174,235 164,234 157,233 149,234 145,235 140,233 141,225 146,222 152,213 154,207
BackFore idle-b -22 -19 -8 0.86 | 126,248 133,242 143,236 151,234 159,234 166,238 173,243 176,250 174,257 168,260 162,256 154,254 145,258 139,265 134,271 127,270 122,263 120,257
BackFist idle-b -19 -20 -18 0.68 | 139,255 153,251 164,254 172,260 176,267 183,269 189,276 188,284 184,294 178,300 165,302 140,303 134,300 127,289 126,282 130,279 126,271 132,268
NearArm load 18 -15 -6 0.95 | 224,211 231,210 239,211 245,215 251,224 253,231 250,237 253,242 248,248 238,250 232,246 226,240 222,233 218,227 218,220
NearFore load 46 -19 -6 0.88 | 246,235 253,231 260,231 267,235 273,242 276,247 284,249 290,255 293,262 289,268 281,270 277,267 270,270 264,268 251,267 245,261 241,251 241,242
NearFist contact 87 -21 -27 0.72 | 255,191 265,187 274,191 278,190 286,189 295,190 302,194 309,199 317,205 321,212 321,224 317,233 312,239 304,244 294,246 284,244 274,243 265,240 259,238 254,233 250,222 250,212 252,200
`.trim().split("\n");

const width = 384;
const gutter = 4;
const scratch = mkdtempSync(join(tmpdir(), "brute-r01-"));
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
		"-define", "png:exclude-chunks=date,time", `PNG32:${join(output, "brute_parts.png")}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/brute.tscn"
bake_scale = 1
atlas_size = Vector2i(${width}, ${height})
parts = {
${entries.join(",\n")}
}
`);
} finally {
	rmSync(scratch, { recursive: true });
}
