// Run with Node.js and ImageMagick 7: node tools/visual/pack_coal_warden_r01.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const source = resolve(root, "docs/visual/art_candidates/enemy/coal_warden/r01/source.png");
const output = resolve(root, "assets/characters/coal_warden_part_atlas");
const sourceSha = "1145d46239c95be3e95633a45743b1a37e8493441b2cf143de938398eb73f980";
if (createHash("sha256").update(readFileSync(source)).digest("hex") !== sourceSha) {
	throw new Error("Unexpected Coal Warden R01 source");
}

// Separate parts, the stock joint's local origin offsets, and world height.
const cuts = [
	["BackThigh", "177x245+585+526", -9, -5, 23],
	["BackCalf", "158x300+1003+522", -7, -5, 24],
	["BackFoot", "244x181+695+800", -8, -7.2, 12],
	["FrontThigh", "210x254+354+531", -10, -5, 23],
	["FrontCalf", "159x294+805+522", -7.8, -5, 24],
	["FrontFoot", "247x191+392+798", -9, -7.2, 12],
	["Torso", "444x494+6+32", -24, -44, 49],
	["Tabard", "326x472+7+524", -10, -3, 29],
	["BackArm", "168x211+711+90", -8, -4, 21],
	["BackFore", "145x222+705+290", -6, -4, 20],
	["Pauldron", "321x309+891+5", -15, -14, 26],
	["Head", "234x310+454+4", -14, -34, 37],
	["ShieldArm", "209x225+940+301", -8, -4, 21],
	["Slab", "334x845+1194+112", -10, -41, 79],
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
		"-define", "png:exclude-chunks=date,time", "PNG32:" + join(output, "coal_warden_parts.png"));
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
