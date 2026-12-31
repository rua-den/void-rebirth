// Run from the repository root with Node.js and ImageMagick 7.
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const sourceDir = resolve(root, "docs/visual/art_candidates/enemy/iron_bailiff/r01");
const output = resolve(root, "assets/characters/iron_bailiff_part_atlas");
const source = join(sourceDir, "source.png");
const { sha256, size, contours, mounts } = JSON.parse(readFileSync(join(sourceDir, "layout.json"), "utf8"));
if (createHash("sha256").update(readFileSync(source)).digest("hex") !== sha256) {
	throw new Error("Unexpected iron_bailiff original source revision");
}

const width = 512;
const gap = 4;
const pixelsPerUnit = 4;
const scratch = mkdtempSync(join(tmpdir(), "iron_bailiff-r01-"));
const magick = (...args) => execFileSync("magick", args);
try {
	mkdirSync(output, { recursive: true });
	for (const [name, { polygon, angle = 0 }] of Object.entries(contours)) {
		const rotation = angle === 0 ? [] : ["-filter", "Point", "-virtual-pixel",
			"transparent", "+distort", "SRT", String(angle), "-trim", "+repage"];
		magick(source, "(", "-size", size, "xc:none", "-fill", "white",
			"-draw", `polygon ${polygon}`, ")", "-compose", "DstIn", "-composite",
			"-trim", "+repage", ...rotation, `PNG32:${join(scratch, name + ".png")}`);
	}

	let x = gap;
	let y = gap;
	let rowHeight = 0;
	const layers = [];
	const entries = [];
	for (const [joint, { art, bounds, brightness = 1 }] of Object.entries(mounts)) {
		const [left, top, worldWidth, worldHeight] = bounds;
		const w = Math.round(worldWidth * pixelsPerUnit);
		const h = Math.round(worldHeight * pixelsPerUnit);
		const cell = join(scratch, joint + ".png");
		magick(join(scratch, art + ".png"), "-filter", "Lanczos", "-resize", `${w}x${h}!`,
			"-channel", "RGB", "-evaluate", "multiply", String(brightness), "+channel", `PNG32:${cell}`);
		if (x + w + gap > width) {
			x = gap;
			y += rowHeight + gap;
			rowHeight = 0;
		}
		layers.push(cell, "-geometry", `+${x}+${y}`, "-compose", "Over", "-composite");
		entries.push(`"${joint}": [${x}, ${y}, ${w}, ${h}, ${left}, ${top}, ${worldWidth}, ${worldHeight}]`);
		x += w + gap;
		rowHeight = Math.max(rowHeight, h);
	}

	const height = y + rowHeight + gap;
	magick("-size", `${width}x${height}`, "xc:none", ...layers, "-strip",
		"-define", "png:exclude-chunks=date,time", `PNG32:${join(output, "iron_bailiff_parts.png")}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/shieldbearer.tscn"
bake_scale = ${pixelsPerUnit}
atlas_size = Vector2i(${width}, ${height})
parts = {
${entries.join(",\n")}
}
`);
} finally {
	rmSync(scratch, { recursive: true });
}
