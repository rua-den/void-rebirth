// Run with Node.js and ImageMagick 7: node tools/visual/pack_bell_ringer_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const review = resolve(root, "docs/visual/art_candidates/enemy/bell_ringer/w24-original");
const output = resolve(root, "assets/characters/bell_ringer_part_atlas");
const source = join(review, "bell_ringer_source.png");
const sourceSha = "82313a1b2159f43daa27451dd6f89bd7edd67aaa3fcd97ce5755e0057f64f33c";
const digest = path => createHash("sha256").update(readFileSync(path)).digest("hex");
if (digest(source) !== sourceSha) {
	throw new Error("Unexpected Bell Ringer source revision");
}

// Coordinates are measured on the unmodified source. Angles align slanted
// upper and lower limbs with the stock local +Y axis around the original
// visible proximal joint. The bell includes its non-moving brass clapper.
const cuts = [
	{ name: "Torso", rect: [438, 0, 326, 302], pivot: [593, 243], scale: 0.121, joint: [0, 0] },
	{ name: "Head", rect: [32, 4, 326, 280], pivot: [230, 177], scale: 0.102, joint: [10, -5] },
	{ name: "Pelvis", rect: [852, 10, 300, 314], pivot: [987, 70], scale: 0.063, joint: [-3, -29], component: 1 },
	{ name: "BellRingerBell", rect: [1274, 26, 216, 254], pivot: [1372, 154], scale: 0.127, joint: [8, 3] },
	{ name: "BackArm", rect: [110, 292, 182, 256], pivot: [215, 335], angle: -21, scale: 0.089, joint: [-5, 1] },
	{ name: "BackFore", rect: [464, 295, 158, 236], pivot: [516, 338], angle: 25, scale: 0.100, joint: [0, 17] },
	{ name: "BackFist", rect: [141, 604, 140, 126], pivot: [205, 658], scale: 0.088, joint: [0, 18] },
	{ name: "FrontArm", rect: [824, 290, 204, 250], pivot: [909, 335], angle: 26, scale: 0.090, joint: [2, 2] },
	{ name: "FrontFore", rect: [1210, 290, 168, 250], pivot: [1265, 334], angle: 25, scale: 0.096, joint: [0, 17] },
	{ name: "BackThigh", rect: [458, 539, 212, 258], pivot: [574, 582], angle: -15, scale: 0.087, joint: [0, 1] },
	{ name: "BackCalf", rect: [1228, 538, 150, 272], pivot: [1316, 580], angle: -16, scale: 0.090, joint: [0, 16] },
	{ name: "BackFoot", rect: [456, 858, 260, 148], pivot: [531, 934], scale: 0.072, joint: [0, 17] },
	{ name: "FrontThigh", rect: [842, 536, 208, 262], pivot: [959, 582], angle: -21, scale: 0.088, joint: [0, 1] },
	{ name: "FrontCalf", rect: [138, 786, 146, 232], pivot: [219, 824], angle: -18, scale: 0.103, joint: [0, 16] },
	{ name: "FrontFoot", rect: [902, 856, 262, 150], pivot: [975, 934], scale: 0.072, joint: [0, 17] },
];
const cutRect = ([x, y, w, h]) => `${w}x${h}+${x}+${y}`;
const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
const scratch = mkdtempSync(join(tmpdir(), "bell-ringer-r01-"));
const atlasWidth = 512;
const gutter = 4;
const density = 2;

try {
	mkdirSync(output, { recursive: true });

	let x = gutter;
	let y = gutter;
	let rowHeight = 0;
	const layers = [];
	const cells = [];
	const layout = {};

	for (const { name, rect: sourceRect, pivot: sourcePivot, angle, scale, joint, component } of cuts) {
		let input = source;
		let rect = sourceRect;
		let pivot = sourcePivot;
		if (angle !== undefined) {
			input = join(scratch, name + "_aligned.png");
			const [px, py] = sourcePivot.map((n, axis) => n - sourceRect[axis]);
			pivot = [160, 60];
			rect = [38, 0, 244, 310];
			magick(source, "-crop", cutRect(sourceRect), "+repage", "-background", "none",
				"-virtual-pixel", "transparent", "-define", "distort:viewport=320x320+0+0",
				"-distort", "SRT", `${px},${py} 1 ${angle} ${pivot.join(",")}`, "+repage", `PNG32:${input}`);
		}
		const [left, top, width, height] = rect;
		const [px, py] = pivot.map((value, axis) => (value - rect[axis]) / density);
		const w = width / density;
		const h = height / density;
		const logicalPerTexel = scale * density;
		const cell = join(scratch, name + ".png");
		const crop = [input, "-crop", cutRect(rect), "+repage"];
		// The pelvis bounding box reaches the next row. Keep its own
		// alpha island and a two-pixel antialiasing margin.
		const isolate = component === undefined ? [] : [
			"(", ...crop, "-alpha", "extract", "-threshold", "20%",
			"-define", "connected-components:mean-color=true",
			"-define", `connected-components:keep=0,${component}`,
			"-connected-components", "8", "-morphology", "Dilate", "Disk:2", "-alpha", "copy", ")",
			"-compose", "DstIn", "-composite",
		];
		magick(...crop, ...isolate, "-filter", "Triangle", "-resize", "50%", `PNG32:${cell}`);
		if (x + w + gutter > atlasWidth) {
			x = gutter;
			y += rowHeight + gutter;
			rowHeight = 0;
		}
		const local = [-(pivot[0] - left) * scale, -(pivot[1] - top) * scale,
			w * logicalPerTexel, h * logicalPerTexel];
		cells.push(`"${name}": [${[x, y, w, h].join(", ")}, ${local.map(n => Number(n.toFixed(3))).join(", ")}]`);
		layout[name] = { rect: [x, y, w, h], pivot: [px, py], joint, render_origin: local.slice(0, 2) };
		layers.push(cell, "-geometry", `+${x}+${y}`, "-compose", "Over", "-composite");
		x += w + gutter;
		rowHeight = Math.max(rowHeight, h);
	}

	const atlasHeight = y + rowHeight + gutter;
	const atlas = join(output, "bell_ringer_parts.png");
	magick("-size", `${atlasWidth}x${atlasHeight}`, "xc:none", ...layers,
		"-strip", "-define", "png:exclude-chunks=date,time", `PNG32:${atlas}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/grunt.tscn"
bake_scale = 1
atlas_size = Vector2i(${atlasWidth}, ${atlasHeight})
parts = {
${cells.join(",\n")}
}
`);
	writeFileSync(join(review, "layout.json"), JSON.stringify({
		schema_version: 1, atlas_size: [atlasWidth, atlasHeight], atlas_sha256: digest(atlas), parts: layout,
	}, null, 2) + "\n");
} finally {
	rmSync(scratch, { recursive: true });
}
