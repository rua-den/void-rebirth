# Third-party techniques in the combat effects

`fx_burst.gd` adapts effect techniques from pixelfx. No source code, sprite, palette or font was copied;
the GDScript is written for this game and its silhouette style. The notice is kept for attribution.

- Source: https://github.com/patch-gg/pixelfx
- Commit: 5294518ce7c72e48b6100a744596e0acf57f2826
- License: MIT (the repository's gallery font is licensed separately and was not used)
- Techniques taken: timed flash beats; a lopsided cross flare whose long ray follows the blow; speed-stretched
  sparks with drag and gravity; a ring that breaks into arcs; debris that lands, hops once and rests; short
  four-point glints. Read from `src/fx/impacts/hit-spark.js`, `src/fx/impacts/crit-hit.js`,
  `src/core/sim.js` and `src/fx/spawn/shatter-death.js`.

## Upstream license

MIT License

Copyright (c) 2026 Patch
Copyright (c) 2026 Hugo Duprez

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

# First-party skill effects

Everything in `skill/` (GDScript, shaders, the looks in `skill_fx_table.gd`) was written for this game.
No third-party code, texture or art is used. The one texture, a seamless noise tile, is generated at run
time by the engine's FastNoiseLite.
