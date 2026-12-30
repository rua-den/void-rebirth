// Run with Node.js and ImageMagick 7: node tools/visual/pack_cinder_bomber_parts.mjs
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const output = resolve(root, "assets/characters/cinder_bomber_part_atlas");
const source = resolve(root, "docs/visual/art_candidates/enemy/cinder-bomber/w24-reference/cinder_bomber_source.png");
const sourceHash = "b3f7e82e2e49d412f9611f49e1b175239d3c4cf429baaf0775e37ef432d40a5b";
if (createHash("sha256").update(readFileSync(source)).digest("hex") !== sourceHash) {
	throw new Error("Unexpected Cinder Bomber source revision");
}


// Source-space masks follow each plate contour. Rotations align the long
// axis to the Grunt joints; destination bounds include their joint overlap.
const cuts = `
Torso 0 -22 -45 45 52 | 267,22 291,10 337,9 373,24 387,47 373,70 358,114 354,136 393,147 423,168 435,165 460,178 478,201 492,233 502,229 519,245 534,281 549,310 556,348 553,386 538,419 511,419 492,448 480,491 436,527 431,569 419,593 369,613 320,618 274,614 237,647 229,645 228,607 198,590 163,599 155,610 139,570 100,598 115,553 127,533 109,506 107,485 124,458 96,450 74,432 59,425 71,406 43,377 27,341 19,312 20,289 12,281 13,265 18,248 28,247 30,210 49,160 72,136 106,115 103,97 113,80 133,78 156,57 185,50 202,50 205,72 224,84 264,88 270,45
Head 0 -12 -13 24 24 | 630,140 670,111 683,86 704,59 757,37 785,43 816,57 840,81 851,95 856,95 871,131 881,168 867,176 853,208 849,246 864,260 842,264 834,277 810,269 799,300 781,291 764,296 744,273 729,264 713,259 695,240 676,242 661,231 644,230 630,217 622,214 630,197 638,188 628,183 633,171 654,157
FrontArm -24 -9 -5 18 23 | 973,126 985,101 1004,76 1034,51 1064,35 1080,20 1096,12 1127,17 1158,34 1184,63 1200,99 1208,135 1186,161 1170,187 1160,199 1145,209 1124,210 1112,230 1101,244 1085,258 1080,298 1072,321 1054,332 1025,335 998,329 974,318 954,301 943,288 945,269 952,244 954,225 961,216 956,197 962,180 971,166 980,153 972,142
BackArm -24 -8 -5 16 22 | 1296,145 1306,126 1328,102 1353,85 1377,71 1389,55 1402,52 1434,58 1459,79 1474,112 1485,138 1490,153 1469,176 1452,199 1445,214 1431,224 1417,219 1403,242 1392,255 1383,275 1379,306 1369,323 1353,332 1329,332 1304,326 1282,315 1268,300 1268,283 1277,257 1280,238 1276,229 1287,207 1284,193 1292,179 1303,168 1297,159
FrontFore 20 -8 -4 16 24 | 916,416 931,390 951,378 975,364 993,363 1008,369 1017,383 1021,406 1041,415 1062,436 1079,466 1084,504 1095,550 1100,573 1107,594 1102,613 1111,636 1100,650 1085,657 1054,665 1036,662 1024,650 1019,636 1005,632 998,618 1000,603 986,581 977,560 968,542 958,531 949,516 936,501 929,474 918,463 911,446
BackFore 20 -7 -4 14 23 | 1129,417 1141,395 1160,380 1182,368 1199,366 1216,374 1228,390 1237,413 1251,426 1263,444 1274,471 1275,495 1278,529 1285,555 1292,580 1291,601 1299,621 1297,639 1286,651 1265,660 1244,663 1229,657 1220,647 1211,629 1203,628 1195,614 1194,597 1184,574 1174,550 1169,530 1156,517 1145,500 1142,479 1130,466 1125,445
BackFist 0 -7 -5 14 12 | 1331,523 1338,496 1358,477 1384,469 1401,473 1412,463 1426,459 1449,466 1462,476 1477,487 1482,510 1478,538 1466,561 1458,578 1443,590 1426,598 1409,596 1388,585 1373,569 1354,566 1341,552
Pelvis 0 -15 -4 30 21 | 607,424 613,406 643,398 683,395 724,398 770,398 809,401 834,408 841,433 848,457 865,475 878,504 880,529 892,560 885,570 895,614 884,629 872,632 858,624 852,598 832,617 810,626 800,646 784,645 776,654 762,656 739,680 733,660 719,638 705,642 695,649 693,631 684,613 670,620 655,623 637,613 628,633 610,625 587,615 567,612 546,614 543,604 552,581 560,569 548,566 549,552 560,530 563,522 556,519 558,506 575,477 588,462 603,453
FrontThigh -8 -8 -4 16 24 | 28,740 56,709 78,694 100,692 118,683 152,688 181,698 207,714 226,737 235,754 237,772 230,793 230,811 232,840 224,860 216,884 204,919 197,939 182,947 174,968 158,981 129,993 99,999 71,998 47,991 38,976 40,955 31,945 25,931 31,916 32,897 37,880 36,866 21,862 14,848 14,822 16,796 22,769
BackThigh -8 -7 -4 14 24 | 300,754 314,729 333,708 351,696 378,695 406,700 434,712 460,731 480,754 489,783 484,794 494,809 489,830 479,851 470,880 456,917 451,933 438,947 437,961 425,978 403,989 372,998 342,999 322,996 308,990 307,965 308,955 299,945 299,930 305,913 308,895 309,876 306,854 295,852 288,843 287,823 290,801 294,778
FrontCalf -10 -7 -4 13 24 | 565,740 589,721 620,707 652,697 673,692 687,701 699,715 702,728 696,745 701,770 697,798 688,835 677,878 672,909 683,927 682,945 693,960 685,974 666,989 641,998 614,1002 590,1002 583,992 583,972 568,959 564,946 568,924 572,897 579,873 577,854 568,830 560,816 555,805 565,781 573,762 559,753
BackCalf -10 -6 -4 12 23 | 778,745 810,728 842,720 869,711 886,720 896,733 886,746 900,762 905,780 899,802 890,830 882,863 873,900 881,916 888,934 897,951 895,966 878,984 852,994 827,999 805,995 798,983 792,967 788,950 782,940 781,921 784,900 789,874 787,854 778,833 773,820 775,803 782,783 785,768 773,761
FrontFoot 0 -6 -7 19 12 | 1001,829 1010,810 1030,803 1052,803 1089,803 1116,802 1131,796 1139,806 1135,821 1127,837 1128,857 1121,876 1118,891 1134,903 1155,908 1181,915 1202,925 1216,945 1220,959 1230,971 1231,984 1224,992 1183,996 1126,999 1079,997 1036,993 1007,991 982,988 983,968 978,953 985,941 985,923 994,909 997,893 1006,878 1008,862 1002,849 994,839
BackFoot 0 -6 -7 18 12 | 1274,840 1282,819 1301,812 1330,813 1355,808 1383,807 1396,801 1404,807 1402,823 1396,846 1398,868 1392,890 1415,901 1440,907 1461,910 1482,920 1496,932 1502,948 1510,960 1513,978 1504,984 1472,985 1444,992 1406,992 1371,991 1334,989 1297,987 1271,984 1274,962 1272,949 1275,930 1284,910 1287,895 1298,875 1292,862 1284,849
`.trim().split("\n");

const width = 512;
const gutter = 4;
const scratch = mkdtempSync(join(tmpdir(), "cinder-bomber-"));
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
		const [name, angle, localX, localY, logicalWidth, logicalHeight] = info.trim().split(/\s+/);
		const cropped = join(scratch, name + ".png");
		const rotation = angle === "0" ? [] : [
			"-interpolate", "nearest-neighbor", "-filter", "Point",
			"-virtual-pixel", "transparent", "+distort", "SRT", angle,
		];
		magick(
			source,
			"(", "-size", "1536x1024", "xc:none", "+antialias", "-fill", "white",
			"-draw", `polygon ${points.trim()}`, ")",
			"-compose", "DstIn", "-composite", "-trim", "+repage",
			...rotation, "-trim", "+repage", "-resize", "50%", `PNG32:${cropped}`,
		);
		const [w, h] = magick("identify", "-format", "%w %h", cropped).split(" ").map(Number);
		if (x + w + gutter > width) {
			x = gutter;
			y += rowHeight + gutter;
			rowHeight = 0;
		}
		layers.push(cropped, "-geometry", `+${x}+${y}`, "-compose", "Over", "-composite");
		entries.push(`"${name}": [${x}, ${y}, ${w}, ${h}, ${localX}, ${localY}, ${logicalWidth}, ${logicalHeight}]`);
		x += w + gutter;
		rowHeight = Math.max(rowHeight, h);
	}
	const height = y + rowHeight + gutter;
	magick("-size", `${width}x${height}`, "xc:none", ...layers, "-strip",
		"-define", "png:exclude-chunks=date,time", `PNG32:${join(output, "cinder_bomber_parts.png")}`);
	writeFileSync(join(output, "manifest.tres"), `[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "res://game/presentation/enemies/scenes/grunt.tscn"
bake_scale = 1
atlas_size = Vector2i(${width}, ${height})
parts = {
${entries.join(",\n")}
}
`);
} finally {
	rmSync(scratch, { recursive: true });
}
