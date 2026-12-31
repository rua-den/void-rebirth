// Run with Node.js and ImageMagick 7: node tools/visual/pack_ember_khan_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const review = resolve(root, "docs/visual/art_candidates/enemy/ember_khan/w24-original");
const output = resolve(root, "assets/characters/ember_khan_part_atlas");
const source = join(review, "ember_khan_source.png");
const sourceSha = "38b34f36c1198a0469eff7d3078937112530d54209bcb1fe780caf6dc424d127";
const digest = path => createHash("sha256").update(readFileSync(path)).digest("hex");
if (digest(source) !== sourceSha) {
	throw new Error("Unexpected Ember Khan source revision");
}

// Source-pixel rectangles and measured pivots. The crown is part of the
// helm. The three solid fins move with the stock shoulder plate. Each cell
// retains its original proportions and maps to one existing joint.
const cuts = [
	{ name: "BackThigh", rect: [850, 504, 216, 252], pivot: [948, 550], scale: 0.19, joint: [-22, 0] },
	{ name: "BackCalf", rect: [82, 754, 198, 260], pivot: [185, 801], scale: 0.19, joint: [0, 34] },
	{ name: "BackFoot", rect: [774, 824, 332, 184], pivot: [889, 938], scale: 0.19, joint: [0, 34] },
	{ name: "FrontThigh", rect: [1246, 506, 210, 250], pivot: [1350, 550], scale: 0.19, joint: [20, 0] },
	{ name: "FrontCalf", rect: [474, 756, 190, 258], pivot: [570, 801], scale: 0.19, joint: [0, 34] },
	{ name: "FrontFoot", rect: [1164, 824, 330, 186], pivot: [1282, 940], scale: 0.19, joint: [0, 34] },
	{ name: "Hips", rect: [1190, 100, 302, 130], pivot: [1339, 166], scale: 0.25, joint: [0, 0] },
	{ name: "Torso", rect: [362, 4, 398, 244], pivot: [550, 205], mount: [550, 260], scale: 0.35, joint: [0, 0] },
	{ name: "ShoulderRock", rect: [800, 4, 344, 244], pivot: [1002, 116], scale: 0.25, joint: [-30, -96] },
	{ name: "Head", rect: [78, 4, 202, 240], pivot: [179, 204], scale: 0.27, joint: [30, -96] },
	{ name: "BackArm", rect: [70, 254, 240, 242], pivot: [196, 286], scale: 0.26, joint: [-34, -74] },
	{ name: "BackFore", rect: [464, 258, 212, 246], pivot: [564, 288], scale: 0.23, joint: [0, 52] },
	{ name: "BackFist", rect: [42, 500, 306, 254], pivot: [193, 615], scale: 0.24, joint: [0, 50] },
	{ name: "NearArm", rect: [840, 254, 238, 242], pivot: [958, 286], scale: 0.26, joint: [38, -76] },
	{ name: "NearFore", rect: [1236, 258, 210, 246], pivot: [1334, 291], scale: 0.23, joint: [0, 52] },
	{ name: "NearFist", rect: [430, 500, 302, 254], pivot: [575, 615], scale: 0.24, joint: [0, 50] },
];
const cutRect = ([x, y, w, h]) => `${w}x${h}+${x}+${y}`;
const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
const scratch = mkdtempSync(join(tmpdir(), "ember-khan-r01-"));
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

	for (const { name, rect, pivot, mount = pivot, scale, joint } of cuts) {
		const [left, top, width, height] = rect;
		const [px, py] = pivot.map((value, axis) => (value - rect[axis]) / density);
		const w = width / density;
		const h = height / density;
		const logicalPerTexel = scale * density;
		const cell = join(scratch, name + ".png");
		magick(source, "-crop", cutRect(rect), "+repage",
			"-filter", "Triangle", "-resize", "50%", `PNG32:${cell}`);
		if (x + w + gutter > atlasWidth) {
			x = gutter;
			y += rowHeight + gutter;
			rowHeight = 0;
		}
		const local = [-(mount[0] - left) * scale, -(mount[1] - top) * scale,
			w * logicalPerTexel, h * logicalPerTexel];
		cells.push(`"${name}": [${[x, y, w, h].join(", ")}, ${local.map(n => Number(n.toFixed(3))).join(", ")}]`);
		layout[name] = { rect: [x, y, w, h], pivot: [px, py], joint, render_origin: local.slice(0, 2) };
		layers.push(cell, "-geometry", `+${x}+${y}`, "-compose", "Over", "-composite");
		x += w + gutter;
		rowHeight = Math.max(rowHeight, h);
	}

	const atlasHeight = y + rowHeight + gutter;
	const atlas = join(output, "ember_khan_parts.png");
	magick("-size", `${atlasWidth}x${atlasHeight}`, "xc:none", ...layers,
		"-strip", "-define", "png:exclude-chunks=date,time", `PNG32:${atlas}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/colossus.tscn"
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
