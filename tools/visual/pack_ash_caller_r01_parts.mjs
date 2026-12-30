// Run with Node.js and ImageMagick 7: node tools/visual/pack_ash_caller_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const review = resolve(root, "docs/visual/art_candidates/enemy/ash_caller/w24-original");
const output = resolve(root, "assets/characters/ash_caller_part_atlas");
const source = join(review, "ash_caller_source.png");
const sourceSha = "5377a29b5ab7f46e1ac53d2c4e53a9670368c6081f4c657cb27a895627251a04";
const digest = path => createHash("sha256").update(readFileSync(path)).digest("hex");
if (digest(source) !== sourceSha) {
	throw new Error("Unexpected Ash Caller source revision");
}

// Source-pixel rectangles and measured joint pivots. Scales are uniform logical
// game pixels per original source pixel. The isolated forearm first rotates
// around its elbow into the stock limb's local +Y axis.
const cuts = [
	{ name: "BackThigh", rect: [52, 384, 282, 380], pivot: [156, 432], scale: 0.058, joint: [0, 0] },
	{ name: "BackCalf", rect: [476, 396, 136, 346], pivot: [541, 440], scale: 0.06, joint: [0, 15] },
	{ name: "BackFoot", rect: [40, 778, 320, 212], pivot: [144, 912], scale: 0.06, joint: [0, 16] },
	{ name: "FrontThigh", rect: [800, 370, 266, 368], pivot: [907, 416], scale: 0.058, joint: [0, 0], component: 3 },
	{ name: "FrontCalf", rect: [1208, 404, 156, 332], pivot: [1287, 449], scale: 0.064, joint: [0, 15] },
	{ name: "FrontFoot", rect: [448, 784, 316, 202], pivot: [553, 910], scale: 0.06, joint: [0, 16] },
	{ name: "Torso", rect: [896, 4, 368, 410], pivot: [1050, 323], scale: 0.092, joint: [0, 0], component: 1 },
	{ name: "Gland", rect: [502, 18, 398, 332], pivot: [675, 185], scale: 0.092, joint: [-13, -20] },
	{ name: "NeckSeg", rect: [1322, 70, 188, 260], pivot: [1436, 126], scale: 0.087, joint: [0, 0] },
	{ name: "Head", rect: [8, 4, 452, 374], pivot: [222, 228], scale: 0.102, joint: [12, -12] },
	{ name: "FrontArm", rect: [870, 736, 148, 276], pivot: [944, 783], scale: 0.055, joint: [10, -6] },
	{ name: "FrontFore", rect: [98, 12, 172, 324], pivot: [175, 55], scale: 0.057, joint: [0, 9] },
];
const cutRect = ([x, y, w, h]) => `${w}x${h}+${x}+${y}`;
const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
const scratch = mkdtempSync(join(tmpdir(), "ash-caller-r01-"));
const atlasWidth = 512;
const gutter = 4;
const density = 2;

try {
	mkdirSync(output, { recursive: true });
	const forearm = join(scratch, "aligned_forearm.png");
	magick(source, "-crop", "292x268+1172+746", "+repage", "-background", "none",
		"-virtual-pixel", "transparent", "-define", "distort:viewport=380x380+0+0",
		"-distort", "SRT", "61,42 1 39 175,55", "+repage", `PNG32:${forearm}`);

	let x = gutter;
	let y = gutter;
	let rowHeight = 0;
	const layers = [];
	const cells = [];
	const layout = {};

	for (const { name, rect, pivot, scale, joint, component } of cuts) {
		const [left, top, width, height] = rect;
		const [px, py] = pivot.map((value, axis) => (value - rect[axis]) / density);
		const w = width / density;
		const h = height / density;
		const logicalPerTexel = scale * density;
		const cell = join(scratch, name + ".png");
		const crop = [name === "FrontFore" ? forearm : source, "-crop", cutRect(rect), "+repage"];
		// The torso and front thigh overlap only in their bounding rectangles.
		// Keep the selected alpha island and its two-pixel antialiasing margin.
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
		layout[name] = { rect: [x, y, w, h], pivot: [px, py], joint };
		layers.push(cell, "-geometry", `+${x}+${y}`, "-compose", "Over", "-composite");
		x += w + gutter;
		rowHeight = Math.max(rowHeight, h);
	}

	const atlasHeight = y + rowHeight + gutter;
	const atlas = join(output, "ash_caller_parts.png");
	magick("-size", `${atlasWidth}x${atlasHeight}`, "xc:none", ...layers,
		"-strip", "-define", "png:exclude-chunks=date,time", `PNG32:${atlas}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/spitter.tscn"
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
