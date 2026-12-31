// Run with Node.js and ImageMagick 7: node tools/visual/pack_abbess_of_tides_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const review = resolve(root, "docs/visual/art_candidates/enemy/abbess_of_tides/w24-original");
const output = resolve(root, "assets/characters/abbess_of_tides_part_atlas");
const source = join(review, "abbess_of_tides_source.png");
const sourceSha = "5d39e0ac3464dcd4975e20f3267d6287533329a78ff7f8e7af16f856f4ea1edb";
const digest = path => createHash("sha256").update(readFileSync(path)).digest("hex");
if (digest(source) !== sourceSha) {
	throw new Error("Unexpected Abbess of Tides source revision");
}

// Measured source rectangles and Warden pivots. Paired limbs reuse
// the same original shape with independent stock registrations. The veils
// inherit the existing mirrored RankEnemyArt attachment scales.
const veil = { rect: [317, 8, 134, 470], pivot: [385, 117], mount: [451, 138], scale: 0.155, joint: [0, 0] };
const cuts = [
	{ name: "Cape", rect: [714, 4, 478, 476], pivot: [1094, 59], scale: 0.31, joint: [0, 0], keep: [0, 1] },
	{ name: "BackThigh", rect: [726, 736, 114, 278], pivot: [784, 781], scale: 0.198, joint: [-8, 4] },
	{ name: "BackCalf", rect: [987, 744, 92, 270], pivot: [1038, 782], scale: 0.204, joint: [0, 44] },
	{ name: "BackFoot", rect: [1244, 801, 186, 194], pivot: [1299, 936], scale: 0.168, joint: [0, 46] },
	{ name: "FrontThigh", rect: [726, 736, 114, 278], pivot: [787, 781], scale: 0.202, joint: [6, 4] },
	{ name: "FrontCalf", rect: [987, 744, 92, 270], pivot: [1038, 782], scale: 0.209, joint: [0, 44] },
	{ name: "FrontFoot", rect: [1244, 801, 186, 194], pivot: [1294, 936], scale: 0.174, joint: [0, 46] },
	{ name: "Torso", rect: [488, 8, 224, 452], pivot: [576, 346], mount: [574, 353], scale: 0.181, joint: [0, 0] },
	{ name: "ThighPlate", rect: [1250, 18, 248, 530], pivot: [1385, 100], scale: 0.105, joint: [0, 0], keep: [0, 1] },
	{ name: "BackPauldron", rect: [33, 459, 222, 272], pivot: [139, 540], scale: 0.173, joint: [-30, 5] },
	{ name: "BackArm", rect: [889, 457, 168, 306], pivot: [981, 508], scale: 0.182, joint: [-16, 6], keep: [0, 1] },
	{ name: "BackFore", rect: [15, 751, 142, 262], pivot: [103, 796], scale: 0.192, joint: [0, 42] },
	{ name: "BackFist", rect: [486, 813, 124, 196], pivot: [552, 902], scale: 0.140, joint: [0, 40] },
	{ name: "NearArm", rect: [1229, 467, 154, 306], pivot: [1298, 521], scale: 0.182, joint: [18, 4] },
	{ name: "NearFore", rect: [268, 758, 122, 256], pivot: [325, 806], scale: 0.211, joint: [0, 42] },
	{ name: "NearFist", rect: [486, 813, 124, 196], pivot: [552, 902], scale: 0.148, joint: [0, 44] },
	{ name: "FrontPauldron", rect: [385, 484, 170, 270], pivot: [471, 563], scale: 0.206, joint: [32, 3] },
	{ name: "Helm", rect: [14, 7, 276, 426], pivot: [164, 230], scale: 0.191, joint: [0, 0] },
	{ name: "AbbessBackVeil", ...veil },
	{ name: "AbbessFrontVeil", ...veil },
	{ name: "AbbessBell", rect: [612, 472, 198, 238], pivot: [712, 586], scale: 0.15, joint: [5, -4] },
];
const cutRect = ([x, y, w, h]) => `${w}x${h}+${x}+${y}`;
const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
const scratch = mkdtempSync(join(tmpdir(), "abbess-of-tides-r01-"));
const atlasWidth = 768;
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

	for (const { name, rect, pivot, mount = pivot, scale, joint, keep } of cuts) {
		const [left, top, width, height] = rect;
		const [px, py] = pivot.map((value, axis) => (value - rect[axis]) / density);
		const w = width / density;
		const h = height / density;
		const logicalPerTexel = scale * density;
		const cell = join(scratch, name + ".png");
		const crop = [source, "-crop", cutRect(rect), "+repage"];
		// Some bounding rectangles intersect neighboring disconnected parts.
		// Keep the selected alpha island and its two-pixel antialiasing margin.
		const isolate = keep === undefined ? [] : [
			"(", ...crop, "-alpha", "extract", "-threshold", "20%",
			"-define", "connected-components:mean-color=true",
			"-define", `connected-components:keep=${keep.join(",")}`,
			"-connected-components", "8", "-morphology", "Dilate", "Disk:2", "-alpha", "copy", ")",
			"-compose", "DstIn", "-composite",
		];
		magick(...crop, ...isolate, "-filter", "Triangle", "-resize", "50%", `PNG32:${cell}`);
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
	const atlas = join(output, "abbess_of_tides_parts.png");
	magick("-size", `${atlasWidth}x${atlasHeight}`, "xc:none", ...layers,
		"-strip", "-define", "png:exclude-chunks=date,time", `PNG32:${atlas}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/warden.tscn"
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
