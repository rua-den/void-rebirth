// Run with Node.js and ImageMagick 7: node tools/visual/pack_colossus_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const output = resolve(root, "assets/characters/colossus_part_atlas");
const source = resolve(root, "assets/review/r01/motion/quarry_colossus/atlas.png");
const sourceHash = "9ed588b90a126453b4de2ba7677b9bd196155ecb82b325148488a8c4c4597a98";
if (createHash("sha256").update(readFileSync(source)).digest("hex") !== sourceHash) {
	throw new Error("Unexpected Quarry Colossus R01 source revision");
}

const poses = { "idle-b": [512, 0], "windup": [0, 1536] };
// Cut paths are in 512px source-cell coordinates. Angles align the source
// segment with the rig node's local +Y. The local rectangle starts at (x, y).
const cuts = `
BackThigh idle-b 0 -20 -6 0.97 | 237,303 245,299 258,304 266,307 275,317 275,325 268,331 263,337 251,337 243,333 235,331
BackCalf windup -50 -20 -7 0.96 | 161,361 165,349 172,341 179,341 186,339 194,339 202,342 206,342 211,349 204,357 196,364 182,370 173,373 165,371
BackFoot windup 0 -25 -14 0.76 | 141,396 147,389 156,384 160,379 170,371 177,371 185,376 191,379 200,383 206,390 208,402 202,405 150,406 142,402
FrontThigh idle-b 5 -21 -7 0.95 | 275,311 281,305 290,301 299,302 306,309 310,320 313,328 309,336 301,345 291,337 280,330 276,323
FrontCalf idle-b 8 -22 -7 0.95 | 279,344 283,340 292,340 299,342 304,338 310,334 316,337 320,348 320,355 313,363 313,371 305,377 296,373 288,375 281,367 277,356
FrontFoot idle-b 0 -25 -15 0.84 | 279,379 285,374 297,371 307,371 314,375 321,380 323,383 328,386 332,392 337,400 331,402 280,402 274,399 275,390
Hips idle-b 0 -34 -20 1.12 | 243,283 258,282 273,286 281,291 294,291 300,296 298,304 292,314 282,320 273,315 267,310 257,304 246,299 241,294
Torso idle-b 0 -64 -104 0.99 | 238,210 247,204 262,203 270,207 279,215 281,221 297,224 308,226 320,234 324,226 335,214 340,223 340,243 351,240 352,245 345,258 342,259 340,269 336,279 335,287 328,293 321,296 308,292 299,296 289,297 279,293 273,288 260,284 246,282 227,276 219,271 222,261 237,254 246,250 253,242 255,233 255,225
ShoulderRock idle-b 0 -44 -47 1.02 | 164,233 168,231 181,236 170,216 169,199 168,197 178,196 198,201 205,210 209,188 214,182 232,172 235,172 238,181 242,197 241,210 249,216 259,222 256,237 252,246 238,258 222,263 215,259 204,263 190,262 176,257 170,250
Head idle-b 0 -21 -22 1.08 | 276,210 279,202 284,200 292,197 300,198 307,201 310,205 312,214 311,220 315,226 308,228 299,225 289,223 282,221 277,217
BackArm windup -114 -20 -10 0.86 | 150,237 159,237 165,244 171,243 180,238 190,239 197,248 200,255 195,261 197,266 210,268 219,276 215,284 206,288 192,283 180,277 173,271 166,262 155,260 147,254
BackFore windup 156 -26 -7 0.88 | 147,229 147,205 155,198 158,194 170,190 178,195 186,199 194,204 201,212 200,224 193,233 181,237 170,244 160,240 149,240
BackFist windup 156 -35 -28 0.83 | 170,179 177,162 188,159 193,153 206,151 215,159 226,157 233,160 236,172 246,178 249,186 244,195 237,200 226,203 219,205 210,210 200,212 194,205 186,202 175,198
NearArm windup 120 -24 -9 1.12 | 297,278 301,268 304,260 312,254 319,249 331,252 339,249 344,252 349,262 349,271 341,274 336,283 324,293 314,296 308,291 303,285
NearFore windup 175 -28 -9 0.96 | 323,240 327,230 329,225 340,224 351,221 359,218 367,216 374,216 378,220 385,221 386,226 381,233 377,236 375,243 371,250 364,256 362,266 355,273 347,273 341,267 340,258 335,253 326,250
NearFist idle-b 0 -32 -29 1.00 | 325,320 331,316 335,313 338,310 346,312 355,316 361,314 368,303 375,303 378,312 376,326 384,333 387,342 386,352 378,361 366,368 353,370 342,366 335,361 332,353 328,349 327,337 323,330
`.trim().split("\n");

const width = 384;
const gutter = 4;
const scratch = mkdtempSync(join(tmpdir(), "colossus-r01-"));
const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
try {
	for (const [name, [x, y]] of Object.entries(poses)) {
		magick(source, "-crop", `512x512+${x}+${y}`, "+repage", join(scratch, name + ".png"));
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
			"(", "-size", "512x512", "xc:none", "+antialias", "-fill", "white",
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
		"-define", "png:exclude-chunks=date,time", `PNG32:${join(output, "colossus_parts.png")}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/colossus.tscn"
bake_scale = 1
atlas_size = Vector2i(${width}, ${height})
parts = {
${entries.join(",\n")}
}
`);
} finally {
	rmSync(scratch, { recursive: true });
}
