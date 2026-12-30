// Run with Node.js and ImageMagick 7: node tools/visual/pack_warden_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const output = resolve(root, "assets/characters/warden_part_atlas");
const motion = resolve(root, "assets/review/r01/motion");
const sources = {
	body: [join(motion, "hollow_warden/atlas.png"), "a5246fe009b418e0ecc009be471d7814a0a1336af40a6466ad1f521636f006c8"],
	sword: [join(motion, "equipment/hollow_warden-sword.png"), "31a7e552174a9130cb0d35ad24a2ef29a079cb5e98742a58f31171d3a991f7be"],
};
for (const [file, hash] of Object.values(sources)) {
	if (createHash("sha256").update(readFileSync(file)).digest("hex") !== hash) {
		throw new Error("Unexpected Hollow Warden R01 source revision: " + file);
	}
}

const poses = {
	"idle-b": [512, 0],
	"walk-a": [1024, 0],
	"walk-c": [0, 512],
	"load": [1024, 512],
	"contact": [1536, 512],
};
// Body cuts use 512px source-cell coordinates. The angles align each limb
// and the original separate greatblade to local +Y. The sword's local
// rectangle is based on the original 65,64 source grip in gear.json.
const cuts = `
Steel sword 75 -27.79 -17.54 0.275 |
Cape idle-b 0 -86 -12 0.98 | 151,245 235,244 251,250 251,256 245,260 236,265 225,277 222,289 232,300 231,309 236,319 241,326 251,337 263,344 258,353 253,363 249,372 246,383 247,390 242,407 148,407
BackThigh contact -49 -15 -8 1.14 | 253,326 262,325 273,327 279,333 276,340 269,345 264,352 255,357 249,360 241,358 235,353 238,346 245,338
BackCalf contact -44 -12 -7 0.87 | 244,350 251,351 256,356 253,362 244,366 237,370 229,376 222,383 215,391 204,395 199,390 202,384 210,379 217,372 222,367 226,359 235,356
BackFoot idle-b 0 -10 -11.50 1.00 | 245,384 251,384 257,386 261,391 264,395 268,398 269,403 242,403 241,401 243,393
FrontThigh walk-c 57 -18 -8 1.38 | 292,323 302,325 311,328 318,335 322,344 318,350 310,354 303,352 297,349 291,342 286,334
FrontCalf walk-c 32 -15 -7 1.03 | 317,346 325,347 331,354 335,362 337,372 342,381 344,388 338,392 330,390 325,384 322,377 318,374 313,366 310,357
FrontFoot idle-b 0 -11 -13.55 1.05 | 295,383 302,385 307,390 313,392 320,396 323,400 323,403 291,403 291,399 294,391
Torso idle-b 0 -29 -60 1.14 | 266,272 274,268 284,269 292,270 302,270 307,275 311,281 308,287 315,294 316,300 310,301 311,309 307,316 303,322 296,324 289,319 282,317 275,311 267,308 262,302 261,293 263,284
ThighPlate idle-b 0 -27 -2 1.05 | 270,313 277,310 283,311 287,314 294,316 301,312 309,316 311,324 309,331 308,339 306,347 302,351 298,347 294,344 288,342 285,338 280,339 276,337 269,338 264,334 264,328 266,320
BackPauldron idle-b 0 -25 -21 0.86 | 230,259 239,260 247,261 252,256 259,260 265,265 269,271 277,274 277,281 271,286 264,282 257,287 252,291 247,288 238,287 230,291 220,297 220,292 225,284 229,279 224,277 219,274 228,272 238,270 235,265
BackArm contact -65 -16 -5 1.17 | 234,291 239,284 245,284 252,286 258,290 269,290 275,293 274,299 270,303 262,308 254,309 248,310 243,308 237,310 232,307 232,300
BackFore contact -23 -12 -6 1.20 | 231,293 237,293 240,299 240,307 237,313 234,320 229,325 224,330 219,329 217,323 218,318 221,313 222,307 224,300
BackFist contact -27 -12 -10 1.06 | 225,326 230,323 237,326 241,330 243,335 240,340 234,342 228,341 225,338 223,333
NearArm load 46 -17 -6 1.19 | 277,290 282,286 289,286 296,288 301,293 307,297 315,302 318,309 313,316 307,317 299,315 293,312 286,312 281,307 277,301
NearFore contact 91 -15 -6 1.19 | 329,296 335,292 344,288 353,286 362,286 368,287 370,292 369,300 364,305 356,307 348,307 342,311 334,313 330,309 328,305
NearFist walk-c 91 -12 -12 1.15 | 316,308 320,307 325,305 330,306 335,310 336,315 334,321 328,324 322,322 317,319 315,316
FrontPauldron load 0 -22 -22 0.87 | 273,279 280,275 290,275 299,270 307,269 317,269 321,269 316,275 312,279 315,284 319,290 311,287 303,286 296,288 290,292 281,290 274,286
Helm idle-b 0 -22 -34 1.08 | 252,234 259,236 267,233 271,227 274,227 279,235 283,233 286,225 291,218 295,222 295,234 300,231 300,244 297,251 293,255 293,262 295,266 291,269 287,266 280,265 273,263 267,260 265,254 261,250 257,244
`.trim().split("\n");

const width = 384;
const gutter = 4;
const scratch = mkdtempSync(join(tmpdir(), "warden-r01-"));
const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
try {
	mkdirSync(output, { recursive: true });
	for (const [name, [x, y]] of Object.entries(poses)) {
		magick(sources.body[0], "-crop", `512x512+${x}+${y}`, "+repage", join(scratch, name + ".png"));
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
			"(", "-size", "512x512", "xc:none", "+antialias", "-fill", "white",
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
		"-define", "png:exclude-chunks=date,time", `PNG32:${join(output, "warden_parts.png")}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/warden.tscn"
bake_scale = 1
atlas_size = Vector2i(${width}, ${height})
parts = {
${entries.join(",\n")}
}
`);
} finally {
	rmSync(scratch, { recursive: true });
}
