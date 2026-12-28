# W15 · Rank I weapon drop check

Run the imported Godot 4.8 project with `--headless -s res://tools/balance/w15_loot.gd` for the full family CSV. Each cell uses 10,000 deterministic eligible weapon draws with seeds 0–9999. The same prefix drives both policies. The original pool uses the five starter families plus Saber, Hammer and Claws where Tier II or III is available. Areas 02 and 03 retain five Tier I families. Area 06 shares its weights across both tiers.

The new rule chooses the profession pool on seven of ten tickets. The remaining three use all families. Within either pool each family keeps the area's weight. Thus a family's probability equals 0.30 times its full-pool share plus 0.70 times its profession-pool share (zero for other professions). Area 01, base characters, first ordinary guarantees and fixed items retain their original draws. The random family in an area clear chest uses its area pool with the promised quality.

Each row shows on-class percentages. Streak counts consecutive off-class drops. First counts eligible weapon drops through the first matching family, assuming the character meets the tier requirement. This conditional benchmark does not measure elapsed play time, XP gates or inventory capacity.

| Area | Profession | Old expected / observed | New expected / observed | Longest streak old / new | First old / new |
|---|---|---|---|---|---|
| 02 | warrior | 20.00% / 19.97% | 76.00% / 75.91% | 40 / 8 | 9 / 1 |
| 02 | archer | 20.00% / 19.67% | 76.00% / 76.56% | 33 / 6 | 2 / 2 |
| 02 | wizard | 20.00% / 19.57% | 76.00% / 75.86% | 36 / 6 | 1 / 1 |
| 02 | brawler | 20.00% / 20.35% | 76.00% / 76.52% | 31 / 6 | 13 / 2 |
| 02 | assassin | 20.00% / 20.26% | 76.00% / 75.93% | 46 / 7 | 21 / 1 |
| 03 | warrior | 20.00% / 19.51% | 76.00% / 76.09% | 38 / 6 | 3 / 1 |
| 03 | archer | 20.00% / 19.53% | 76.00% / 76.02% | 42 / 6 | 10 / 1 |
| 03 | wizard | 20.00% / 20.14% | 76.00% / 76.14% | 38 / 8 | 10 / 1 |
| 03 | brawler | 20.00% / 19.64% | 76.00% / 76.16% | 32 / 6 | 12 / 1 |
| 03 | assassin | 20.00% / 19.61% | 76.00% / 75.83% | 36 / 7 | 1 / 1 |
| 04 | warrior | 37.50% / 37.68% | 76.00% / 75.64% | 19 / 6 | 3 / 1 |
| 04 | archer | 12.50% / 12.75% | 76.00% / 76.16% | 56 / 7 | 3 / 3 |
| 04 | wizard | 12.50% / 12.39% | 76.00% / 75.90% | 67 / 5 | 6 / 1 |
| 04 | brawler | 25.00% / 24.71% | 76.00% / 76.42% | 28 / 7 | 25 / 1 |
| 04 | assassin | 12.50% / 12.62% | 76.00% / 75.89% | 65 / 5 | 1 / 1 |
| 05 | warrior | 37.50% / 36.70% | 76.00% / 76.23% | 17 / 8 | 1 / 3 |
| 05 | archer | 12.50% / 13.01% | 76.00% / 76.82% | 60 / 7 | 21 / 1 |
| 05 | wizard | 12.50% / 12.90% | 76.00% / 75.51% | 51 / 5 | 8 / 1 |
| 05 | brawler | 25.00% / 25.75% | 76.00% / 75.72% | 35 / 5 | 7 / 1 |
| 05 | assassin | 12.50% / 12.85% | 76.00% / 75.73% | 54 / 8 | 4 / 1 |
| 06 | warrior | 37.50% / 37.57% | 76.00% / 76.29% | 19 / 5 | 2 / 1 |
| 06 | archer | 12.50% / 12.63% | 76.00% / 76.21% | 50 / 6 | 3 / 1 |
| 06 | wizard | 12.50% / 12.19% | 76.00% / 76.07% | 50 / 6 | 1 / 1 |
| 06 | brawler | 25.00% / 25.64% | 76.00% / 76.41% | 30 / 5 | 2 / 1 |
| 06 | assassin | 12.50% / 12.87% | 76.00% / 76.84% | 46 / 6 | 5 / 1 |
| 07 | warrior | 40.00% / 40.15% | 76.67% / 76.15% | 19 / 5 | 3 / 1 |
| 07 | archer | 10.00% / 9.88% | 75.00% / 74.71% | 82 / 6 | 14 / 1 |
| 07 | wizard | 10.00% / 10.35% | 75.00% / 75.18% | 73 / 6 | 2 / 1 |
| 07 | brawler | 20.00% / 20.17% | 75.00% / 75.12% | 48 / 6 | 2 / 2 |
| 07 | assassin | 20.00% / 19.96% | 78.33% / 78.57% | 32 / 5 | 4 / 2 |
| 08 | warrior | 27.27% / 27.29% | 75.00% / 75.08% | 26 / 6 | 6 / 2 |
| 08 | archer | 18.18% / 18.52% | 76.67% / 76.39% | 35 / 5 | 15 / 2 |
| 08 | wizard | 18.18% / 18.35% | 76.67% / 76.91% | 50 / 5 | 2 / 1 |
| 08 | brawler | 27.27% / 27.47% | 76.67% / 76.30% | 27 / 6 | 3 / 1 |
| 08 | assassin | 9.09% / 9.75% | 75.00% / 74.53% | 66 / 6 | 4 / 1 |

## Outlier review

All new family counts were within three binomial standard errors. Two baseline cells crossed that threshold. Area 03 Archer Gloves drew 2,142 against 2,000 expected. Area 08 Archer Claws drew 809 against 909.09 expected. A separate block with seeds 10,000–19,999 gave 1,926 and 916 respectively. Combined deviations are within three standard errors. Both baseline buckets have unit weight. The boundary test enumerates the projection from every profession ticket back to the corresponding full-pool ticket and checks invalid tickets and fallback behavior.
