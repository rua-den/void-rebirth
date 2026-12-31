// Run with Node.js and ImageMagick 7: node tools/visual/pack_totem_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const output = resolve(root, "assets/characters/totem_part_atlas");
const source = resolve(root, "docs/visual/art_candidates/enemy/totem/w24-reference/abbey_totem_source.png");
const sourceHash = "9360a8878bebb57f99bcf4181ae78d40f7390661dfa6e0e9983ed8329cc77753";
if (createHash("sha256").update(readFileSync(source)).digest("hex") !== sourceHash) {
	throw new Error("Unexpected Abbey Totem source revision");
}

// The six layers fit the original stock painters in rig-local units.
// The left painter already mirrors X, so its source shard is pre-flopped.
const cuts = `
TotemPlinth -18 -9 37 10 | 35,472 43,451 83,399 92,376 102,365 137,346 399,345 418,352 439,366 449,389 465,419 486,451 493,476 486,481 41,480
TotemMonolith -11 -54 22 48 | 654,158 679,139 715,109 746,73 754,57 775,39 795,19 804,13 807,18 806,72 813,83 822,84 830,116 842,129 854,132 885,164 889,173 879,247 872,311 867,370 857,412 846,477 843,491 834,497 795,500 742,499 705,495 693,490 682,423 668,349 667,287 660,230
TotemProngLeft 4 -51 13 30 flip | 1114,532 1120,531 1141,539 1170,555 1205,579 1242,608 1280,644 1314,682 1341,722 1366,766 1388,812 1405,856 1404,863 1390,872 1380,894 1373,919 1368,948 1372,985 1364,991 1205,992 1199,989 1200,963 1204,954 1220,943 1234,928 1242,902 1246,867 1246,826 1240,779 1227,728 1207,677 1180,626 1148,577 1126,551
TotemProngRight 4 -51 13 30 | 1160,352 1175,316 1199,269 1228,222 1259,179 1291,141 1328,107 1362,80 1395,56 1428,37 1448,29 1451,34 1434,52 1407,80 1384,109 1359,144 1339,180 1327,217 1319,249 1315,290 1317,339 1322,385 1336,425 1355,448 1356,482 1351,485 1190,485 1184,480 1185,440 1182,412 1175,389 1164,368
TotemWard -6 -6 12 12 | 263,584 302,589 339,603 370,624 395,653 417,686 434,731 442,775 440,817 430,859 411,896 383,927 350,949 313,962 269,968 228,966 184,955 144,934 111,902 88,867 74,829 67,790 69,749 81,706 101,669 130,636 165,613 198,597 231,588
TotemInlay -5 -25 10 10 | 764,615 773,614 873,759 871,768 776,932 769,938 762,935 664,770 666,760
`.trim().split("\n");

const width = 256;
const padding = 4;
const pixelsPerUnit = 4;
const scratch = mkdtempSync(join(tmpdir(), "abbey-totem-r01-"));
const magick = (...args) => execFileSync("magick", args);
try {
	mkdirSync(output, { recursive: true });
	let x = padding;
	let y = padding;
	let rowHeight = 0;
	const layers = [];
	const entries = [];
	for (const cut of cuts) {
		const [placement, contour] = cut.split("|");
		const [label, left, top, worldWidth, worldHeight, flip] = placement.trim().split(/\s+/);
		const cellWidth = Number(worldWidth) * pixelsPerUnit;
		const cellHeight = Number(worldHeight) * pixelsPerUnit;
		const cell = join(scratch, label + ".png");
		magick(source, "(", "-size", "1536x1024", "xc:none", "-fill", "white",
			"-draw", `polygon ${contour.trim()}`, ")", "-compose", "DstIn",
			"-composite", "-trim", "+repage", ...(flip ? ["-flop"] : []),
			"-filter", "Lanczos", "-resize", `${cellWidth}x${cellHeight}!`, `PNG32:${cell}`);
		if (x + cellWidth + padding > width) {
			x = padding;
			y += rowHeight + padding;
			rowHeight = 0;
		}
		layers.push(cell, "-geometry", `+${x}+${y}`, "-compose", "Over", "-composite");
		entries.push(`"${label}": [${x}, ${y}, ${cellWidth}, ${cellHeight}, ${left}, ${top}, ${worldWidth}, ${worldHeight}]`);
		x += cellWidth + padding;
		rowHeight = Math.max(rowHeight, cellHeight);
	}
	const height = y + rowHeight + padding;
	magick("-size", `${width}x${height}`, "xc:none", ...layers, "-strip",
		"-define", "png:exclude-chunks=date,time", `PNG32:${join(output, "totem_parts.png")}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/grunt.tscn"
bake_scale = ${pixelsPerUnit}
atlas_size = Vector2i(${width}, ${height})
parts = {
${entries.join(",\n")}
}
`);
} finally {
	rmSync(scratch, { recursive: true });
}
