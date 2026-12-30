// Run with Node.js and ImageMagick 7: node tools/visual/pack_splitter_child_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const source = resolve(root, "docs/visual/art_candidates/enemy/splitter_child/r01");
const output = resolve(root, "assets/characters/splitter_child_part_atlas");
const { sources } = JSON.parse(readFileSync(join(source, "handoff.json"), "utf8"));
const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
for (const { file, sha256 } of sources) {
	const hash = createHash("sha256").update(readFileSync(join(source, file))).digest("hex");
	if (hash !== sha256) throw new Error("Unexpected Splitter Child source revision: " + file);
}

// Each entry gives the stock rig name, source, clockwise rotation, local
// rectangle origin, world width and value. The optional polygon isolates
// a segment from an original appendage. Facing is mirrored by the rig.
const cuts = `
Torso torso 0 -15 -30 29 100 |
Head head 0 -10 -15 28 100 | 333,165 1010,180 1200,484 1216,533 1113,577 1049,624 1030,650 1004,652 979,654 936,685 889,682 822,695 733,657 681,664 626,651 573,674 524,709 494,779 456,804 356,766 329,671
Jaw head 0 -8 -3 22 100 | 472,738 511,705 571,673 626,656 676,675 733,655 825,701 887,695 938,684 966,661 991,642 1016,683 1044,652 1057,622 1086,621 1112,660 1131,711 1094,786 1012,827 696,861 518,852 474,811
BackWing wing 0 -24.25 -7.5 26.5 72 |
FrontWing wing 0 -28.75 -9 31.5 100 |
BackArm arm 14 -2.6 -2.5 6.0 76 | 200,400 450,386 518,443 519,530 500,628 496,734 510,769 456,805 413,795 367,777 347,650 292,563 254,507
FrontArm arm 14 -2.8 -2.5 6.7 100 | 200,400 450,386 518,443 519,530 500,628 496,734 510,769 456,805 413,795 367,777 347,650 292,563 254,507
BackFore arm 22 -2.3 -2.0 4.8 76 | 410,769 501,712 552,744 565,823 578,866 598,943 620,1010 671,1084 642,1139 615,1171 536,1194 505,1160 516,1098 483,1037 421,998 386,941 379,857
FrontFore arm 22 -2.4 -2.0 5.2 100 | 410,769 501,712 552,744 565,823 578,866 598,943 620,1010 671,1084 642,1139 615,1171 536,1194 505,1160 516,1098 483,1037 421,998 386,941 379,857
BackClaw arm 18 -2.5 -2.0 6.4 76 | 540,1150 634,1084 665,1061 712,1143 709,1189 753,1191 825,1237 862,1342 837,1458 756,1479 683,1477 643,1484 528,1429 512,1334 539,1265
FrontClaw arm 18 -2.6 -2.0 7.1 100 | 540,1150 634,1084 665,1061 712,1143 709,1189 753,1191 825,1237 862,1342 837,1458 756,1479 683,1477 643,1484 528,1429 512,1334 539,1265
BackThigh leg -27 -4.2 -2.5 8.6 74 | 594,128 962,107 979,260 936,354 855,432 788,491 738,549 696,560 659,531 641,485 600,385
FrontThigh leg -27 -4.8 -2.5 10 100 | 594,128 962,107 979,260 936,354 855,432 788,491 738,549 696,560 659,531 641,485 600,385
BackCalf leg -23 -2.7 -2.5 4.9 75 | 660,479 709,500 739,542 703,578 653,603 614,644 582,680 568,738 587,781 562,825 509,844 478,826 484,772 480,714 505,654 528,584 554,542 590,507
FrontCalf leg -23 -3.0 -2.4 5.5 100 | 660,479 709,500 739,542 703,578 653,603 614,644 582,680 568,738 587,781 562,825 509,844 478,826 484,772 480,714 505,654 528,584 554,542 590,507
BackFoot leg 0 -2.7 -1.4 10.2 76 | 493,781 544,768 582,769 633,796 691,786 751,804 803,858 819,893 809,919 468,923 470,838
FrontFoot leg 0 -3.2 -1.4 11.1 100 | 493,781 544,768 582,769 633,796 691,786 751,804 803,858 819,893 809,919 468,923 470,838
Tail1 tail 2 -3.7 -2.1 8.7 100 | 137,250 291,242 410,244 487,271 579,257 596,347 584,433 535,487 519,567 511,633 548,746 514,791 450,831 401,828 348,797 298,733 261,666 221,594 198,517 144,456
Tail2 tail 21 -3.1 -2.2 6.3 100 | 385,802 490,764 526,751 618,827 628,888 635,927 674,967 684,1002 644,1015 604,991 553,989 507,1010 452,983 445,906 404,869
Stinger tail 28 -3.2 -2.0 6.3 100 | 497,988 551,957 600,960 650,977 691,997 710,1041 728,1155 716,1239 678,1243 600,1178 533,1114 520,1052
`.trim().split("\n");

const width = 512;
const guard = 4;
const pixelsPerUnit = 4;
const scratch = mkdtempSync(join(tmpdir(), "splitter-child-r01-"));
try {
	mkdirSync(output, { recursive: true });
	for (const { file } of sources) {
		magick(join(source, file), "-channel", "A", "-level", "44%,100%", "+channel",
			`PNG32:${join(scratch, file)}`);
	}

	const pieces = [];
	for (const cut of cuts) {
		const [info, points] = cut.split("|");
		const [name, art, angle, left, top, worldWidth, brightness] = info.trim().split(/\s+/);
		const input = join(scratch, art + ".png");
		const cell = join(scratch, name + ".png");
		const dimensions = magick("identify", "-format", "%wx%h", input);
		const mask = points.trim() ? ["(", "-size", dimensions, "xc:none", "+antialias",
			"-fill", "white", "-draw", `polygon ${points.trim()}`, ")",
			"-compose", "DstIn", "-composite"] : [];
		const rotation = angle === "0" ? [] : ["-interpolate", "nearest-neighbor",
			"-filter", "Point", "-virtual-pixel", "transparent", "+distort", "SRT", angle];
		magick(input, ...mask, "-trim", "+repage", ...rotation, "-trim", "+repage",
			"-channel", "RGB", "-evaluate", "multiply", String(Number(brightness) / 100), "+channel",
			"-filter", "Lanczos", "-resize", `${Math.round(Number(worldWidth) * pixelsPerUnit)}x`,
			`PNG32:${cell}`);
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
		"-define", "png:exclude-chunks=date,time", `PNG32:${join(output, "splitter_child_parts.png")}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/swarmer.tscn"
bake_scale = ${pixelsPerUnit}
atlas_size = Vector2i(${width}, ${height})
parts = {
${entries.join(",\n")}
}
`);
} finally {
	rmSync(scratch, { recursive: true });
}
