# Rust Foundry Turret R01 source

The original seven-module ImageGen output is archived as `source.png`. ImageGen output `exec-8c640404-5892-4915-b29b-f60b98ac8b12`. SHA-256 `c922c2c11d7d88b2bd6c7924cbad14b6b7404aa3fd91a278809b3587269c1b28`.

The atlas replaces the existing stationary Turret’s seven root-level painters. The chassis, stem, housing, barrel sleeve, collar, indicator ring and glass retain their existing mounting order and pivots. The glass and ring share the original indicator pivot. Source art stays under the existing export-excluded `docs/*` path.

Rebuild the texture and manifest from the recorded source contours and joint-local bounds with Node.js and ImageMagick 7.

```sh
node tools/visual/pack_turret_r01_parts.mjs
```
