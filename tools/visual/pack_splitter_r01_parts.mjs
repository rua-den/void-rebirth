// Run with Node.js and ImageMagick 7: node tools/visual/pack_splitter_r01_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const output = resolve(root, "assets/characters/splitter_part_atlas");
// Exact candidate source for the Splitter profile. The Library filename
// identifies it as Volcanic Splitter Enemy Sprite Sheet.png (libfile_e0b96f4c96048191bb4a932246405e8b).
// This sheet's relationship to the earlier visual approval is pending verification.
const source = resolve(root, "docs/visual/art_candidates/enemy/splitter/w24-reference/volcanic_splitter_source.png");
const sourceHash = "30cb322cc002eca362d32f5b57f1d7b92127dfb3a0e94245d11acf7022d239a0";
if (createHash("sha256").update(readFileSync(source)).digest("hex") !== sourceHash) {
	throw new Error("Unexpected Volcanic Splitter source revision");
}

// Coordinates are in the original sheet. The shoulder spurs share stable
// Torso pivots with the old ChestPlate and ChestSeam painters, while the
// leg and arm plates follow the animated joints used by RankEnemyArt.
const cuts = `
Torso 0 -38 -48 0.20 | 1037,257 1410,257 1410,595 1037,595
BackArm -17 -17 -11 0.151 | 743,252 1000,252 1000,525 743,525
NearArm 12 -18 -10 0.155 | 1438,256 1684,256 1684,524 1438,524
Head 0 -24 -9 0.17 | 1417,27 1712,27 1712,254 1417,254
ChestPlate 0 -65 -84 0.20 | 787,44 1037,44 1037,263 787,263
ChestSeam 0 -45 -95 0.19 | 1126,47 1333,47 1333,256 1126,256
BackFore 14 -18 -8 0.18 | 733,542 894,542 909,586 922,623 923,655 951,670 962,680 935,681 913,679 890,678 865,678 843,690 821,705 801,719 783,731 753,747 734,699
NearFore -20 -20 -8 0.178 | 1455,527 1678,527 1685,633 1705,663 1727,697 1719,712 1699,699 1677,694 1646,685 1619,680 1585,683 1557,694 1524,704 1491,705 1471,680
BackFist 14 -22 -16 0.17 | 764,724 792,708 823,690 848,683 883,683 915,680 944,684 968,695 987,713 1001,762 1000,825 757,829 750,787
NearFist -15 -23 -17 0.167 | 1463,714 1507,691 1551,681 1580,690 1614,690 1646,698 1678,704 1708,718 1731,728 1740,779 1735,830 1459,831
FrontThigh 12 -15 -10 0.20 | 1248,627 1424,627 1424,739 1396,749 1370,742 1346,728 1319,725 1287,727 1255,712
BackThigh 6 -14 -10 0.20 | 1055,626 1204,626 1204,738 1169,747 1141,741 1116,731 1093,729 1071,717 1057,704
BackCalf -24 -13 -7 0.27 | 1116,703 1144,707 1174,713 1188,726 1180,746 1150,758 1134,775 1113,790 1075,792 1060,778 1061,744 1088,720
FrontCalf -23 -13 -5 0.28 | 1325,705 1360,711 1394,725 1405,745 1395,758 1374,766 1365,782 1343,794 1299,791 1289,775 1290,748 1301,727
BackFoot 0 -11 -4.98 0.203 | 1022,779 1045,774 1070,767 1108,766 1142,776 1178,795 1201,824 1022,829
FrontFoot 0 -12 -6.34 0.23 | 1275,780 1298,772 1330,767 1370,771 1400,786 1428,815 1428,827 1274,827
Belt 0 -20 4 0.28 | 352,595 369,585 388,577 408,566 423,567 434,573 445,588 455,604 455,616 452,624 440,628 424,629 410,626 397,622 381,619 367,613 354,608
`.trim().split("\n");

const width = 1024;
const gutter = 4;
const scratch = mkdtempSync(join(tmpdir(), "splitter-r01-"));
const magick = (...args) => execFileSync("magick", args, { encoding: "utf8" });
try {
	mkdirSync(output, { recursive: true });
	let x = gutter;
	let y = gutter;
	let rowHeight = 0;
	const layers = [];
	const entries = [];
	for (const cut of cuts) {
		const [info, points] = cut.split("|");
		const [name, angle, localX, localY, scale] = info.trim().split(/\s+/);
		const cropped = join(scratch, name + ".png");
		const rotation = angle === "0" ? [] : [
			"-interpolate", "nearest-neighbor", "-filter", "Point",
			"-virtual-pixel", "transparent", "+distort", "SRT", angle,
		];
		magick(
			source,
			"(", "-size", "1774x887", "xc:none", "+antialias", "-fill", "white",
			"-draw", `polygon ${points.trim()}`, ")",
			"-compose", "DstIn", "-composite", "-trim", "+repage",
			...rotation, "-trim", "+repage", `PNG32:${cropped}`,
		);
		const [w, h] = magick("identify", "-format", "%w %h", cropped).split(" ").map(Number);
		if (x + w + gutter > width) {
			x = gutter;
			y += rowHeight + gutter;
			rowHeight = 0;
		}
		layers.push(cropped, "-geometry", `+${x}+${y}`, "-compose", "Over", "-composite");
		entries.push(`"${name}": [${x}, ${y}, ${w}, ${h}, ${localX}, ${localY}, ${(w * Number(scale)).toFixed(2)}, ${(h * Number(scale)).toFixed(2)}]`);
		x += w + gutter;
		rowHeight = Math.max(rowHeight, h);
	}
	const height = y + rowHeight + gutter;
	magick("-size", `${width}x${height}`, "xc:none", ...layers, "-strip",
		"-define", "png:exclude-chunks=date,time", `PNG32:${join(output, "splitter_parts.png")}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/brute.tscn"
bake_scale = 1
atlas_size = Vector2i(${width}, ${height})
parts = {
${entries.join(",\n")}
}
`);
} finally {
	rmSync(scratch, { recursive: true });
}
