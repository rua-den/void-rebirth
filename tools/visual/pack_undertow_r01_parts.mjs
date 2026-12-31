// Run with Node.js and ImageMagick 7: node tools/visual/pack_undertow_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const review = resolve(root, "docs/visual/art_candidates/enemy/undertow/w24-original");
const output = resolve(root, "assets/characters/undertow_part_atlas");
const { source } = JSON.parse(readFileSync(join(review, "handoff.json"), "utf8"));
const input = join(review, source.file);
const sourceHash = createHash("sha256").update(readFileSync(input)).digest("hex");
if (sourceHash !== source.sha256) throw new Error("Unexpected Undertow source revision");

const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
const sourceSize = magick("identify", "-format", "%wx%h", input);
const width = 512;
const guard = 4;
const pixelsPerUnit = 4;
const scratch = mkdtempSync(join(tmpdir(), "undertow-r01-"));

// Source-space masks follow the six isolated originals and the visible plate
// seams. Rotations align appendages to the stock local +Y axis. The base rig
// handles facing. The far leg reuses its original with a lower value.
const torso = "6,145 480,145 480,400 6,400";
const shell = "502,112 1024,112 1024,416 502,416";
const head = "1072,180 1512,180 1512,411 1072,411";
const neck = "162,644 369,644 369,879 162,879";
const upperArm = "609,553 807,553 809,657 743,706 728,738 665,730 625,732";
const forearm = "622,722 673,718 732,730 754,761 795,818 896,849 900,979 775,979 709,900 655,845 623,793";
const thigh = "1140,526 1355,526 1355,702 1296,766 1253,750 1200,736 1144,707";
const calf = "1204,731 1254,752 1300,764 1272,819 1248,883 1214,890 1179,906 1160,882 1160,783";
const foot = "1176,882 1207,887 1230,861 1245,858 1433,904 1438,983 1139,983 1141,916";

const cuts = [
	// Stock rig name, mask, rotation, left/top, world width, value.
	["Torso", torso, 0, -32, -18, 50, 100],
	["Gland", shell, 0, -16, -12.5, 36, 100],
	["Head", head, 0, -17.5, -13, 41, 100],
	["NeckSeg", neck, 0, -10, -4.5, 20, 100],
	["FrontArm", upperArm, -22, -4.4, -3.0, 9.5, 100],
	["FrontFore", forearm, 38, -3.15, -2.5, 7.0, 100],
	["BackThigh", thigh, 12, -7, -3.5, 14.5, 76],
	["FrontThigh", thigh, 12, -7.5, -3.75, 15.5, 100],
	["BackCalf", calf, -21, -4.4, -3.0, 9.0, 78],
	["FrontCalf", calf, -21, -4.8, -3.0, 9.8, 100],
	["BackFoot", foot, 0, -5.15, -5.5, 16.5, 76],
	["FrontFoot", foot, 0, -5.55, -5.75, 18, 100],
];

try {
	mkdirSync(output, { recursive: true });
	const pieces = [];
	for (const [name, polygon, angle, left, top, worldWidth, brightness] of cuts) {
		const cell = join(scratch, name + ".png");
		const rotation = angle === 0 ? [] : ["-interpolate", "nearest-neighbor",
			"-filter", "Point", "-virtual-pixel", "transparent", "+distort", "SRT", String(angle)];
		magick(input, "-channel", "A", "-level", "40%,100%", "+channel",
			"(", "-size", sourceSize, "xc:none", "+antialias", "-fill", "white",
			"-draw", "polygon " + polygon, ")", "-compose", "DstIn", "-composite",
			"-trim", "+repage", ...rotation, "-trim", "+repage",
			"-channel", "RGB", "-evaluate", "multiply", String(brightness / 100), "+channel",
			"-filter", "Lanczos", "-resize", `${Math.round(worldWidth * pixelsPerUnit)}x`, `PNG32:${cell}`);
		const [w, h] = magick("identify", "-format", "%w %h", cell).split(" ").map(Number);
		pieces.push({ name, cell, w, h, left, top });
	}

	let x = guard;
	let y = guard;
	let rowHeight = 0;
	const layers = [];
	const entries = [];
	for (const { name, cell, w, h, left, top } of pieces.sort((a, b) => b.h - a.h)) {
		if (x + w + guard > width) {
			x = guard;
			y += rowHeight + guard;
			rowHeight = 0;
		}
		layers.push(cell, "-geometry", `+${x}+${y}`, "-compose", "Over", "-composite");
		entries.push(`"${name}": [${x}, ${y}, ${w}, ${h}, ${left}, ${top}, ${w / pixelsPerUnit}, ${h / pixelsPerUnit}]`);
		x += w + guard;
		rowHeight = Math.max(rowHeight, h);
	}
	const height = y + rowHeight + guard;
	magick("-size", `${width}x${height}`, "xc:none", ...layers, "-strip",
		"-define", "png:exclude-chunks=date,time", `PNG32:${join(output, "undertow_parts.png")}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/spitter.tscn"
bake_scale = ${pixelsPerUnit}
atlas_size = Vector2i(${width}, ${height})
parts = {
${entries.join(",\n")}
}
`);
} finally {
	rmSync(scratch, { recursive: true });
}
