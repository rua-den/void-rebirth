// Run with Node.js and ImageMagick 7: node tools/visual/pack_drowned_prior_r01.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const source = resolve(root, "docs/visual/art_candidates/enemy/drowned_prior/r01/source.png");
const output = resolve(root, "assets/characters/drowned_prior_part_atlas");
const sourceSha = "05b4471fd5fdbd9d76c788a9208206df01c16559d4579c0001b40150d1f1b265";
if (createHash("sha256").update(readFileSync(source)).digest("hex") !== sourceSha) {
	throw new Error("Unexpected Drowned Prior R01 source");
}

// Separate parts, the stock joint's local origin offsets, and world height.
const cuts = [
	["BackThigh", "157x230+687+518", -9, -5, 23],
	["BackCalf", "139x251+701+744", -7, -5, 24],
	["BackFoot", "185x163+1078+824", -8, -7.2, 12],
	["FrontThigh", "157x229+511+518", -9, -5, 23],
	["FrontCalf", "132x252+537+744", -8, -5, 24],
	["FrontFoot", "185x166+877+824", -9, -7.2, 12],
	["Torso", "355x486+356+34", -18, -42, 45],
	["Tabard", "263x562+746+23", -7, -3, 30],
	["BackArm", "174x279+1042+24", -8, -5, 23],
	["BackFore", "133x228+1064+296", -7, -4, 20],
	["Pauldron", "273x470+13+518", -11, -12, 31],
	["Head", "291x513+12+5", -12, -40, 44],
	["ShieldArm", "197x463+297+522", -6, -5, 28],
	["Slab", "287x605+1230+125", -10, -41, 79],
	["DrownedPriorBell", "185x245+1324+743", -10, -14, 29],
];

const width = 512;
const padding = 4;
const pixelsPerUnit = 5;
const scratch = mkdtempSync(join(tmpdir(), "coal-warden-atlas-"));
const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
try {
	mkdirSync(output, { recursive: true });
	const layers = [];
	const entries = [];
	let left = padding;
	let top = padding;
	let rowHeight = 0;
	for (const [name, region, jointX, jointY, worldHeight] of cuts) {
		const file = join(scratch, name + ".png");
		magick(source, "-crop", region, "+repage", "-channel", "A", "-level", "3%,100%", "+channel",
			"-trim", "+repage", "-filter", "Lanczos", "-resize", "x" + worldHeight * pixelsPerUnit,
			"PNG32:" + file);
		const [w, h] = magick("identify", "-format", "%w %h", file).split(" ").map(Number);
		if (w + 2 * padding > width) throw new Error(name + " exceeds atlas width");
		if (left + w + padding > width) {
			left = padding;
			top += rowHeight + padding;
			rowHeight = 0;
		}
		layers.push(file, "-geometry", "+" + left + "+" + top, "-compose", "Over", "-composite");
		const placement = [left, top, w, h, jointX, jointY, w / pixelsPerUnit, h / pixelsPerUnit];
		entries.push(JSON.stringify(name) + ": " + JSON.stringify(placement));
		left += w + padding;
		rowHeight = Math.max(rowHeight, h);
	}
	const height = top + rowHeight + padding;
	magick("-size", width + "x" + height, "xc:none", ...layers, "-strip",
		"-define", "png:exclude-chunks=date,time", "PNG32:" + join(output, "drowned_prior_parts.png"));
	writeFileSync(join(output, "manifest.tres"), [
		'[gd_resource type="Resource" format=3]', "",
		'[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]',
		"", "[resource]", 'script = ExtResource("1_manifest")', "version = 1",
		'source_scene = "res://game/presentation/enemies/scenes/shieldbearer.tscn"', "bake_scale = 1",
		"atlas_size = Vector2i(" + width + ", " + height + ")",
		"parts = {", entries.join(",\n"), "}", "",
	].join("\n"));
} finally {
	rmSync(scratch, { recursive: true });
}
