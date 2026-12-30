# Cinder Bomber Part Atlas source

The original W24 ImageGen concept sheet is archived here as `cinder_bomber_source.png`. ImageGen output ID `exec-0210c5cf-769a-4c10-a44d-7dd6aafbd9cd`. SHA-256 `b3f7e82e2e49d412f9611f49e1b175239d3c4cf429baaf0775e37ef432d40a5b`.

The 1536 × 1024 sheet supplies 14 separately mounted pieces. The torso includes the furnace tank, braces and chimney. The original Grunt cleaver remains on its authored joint. The source is excluded from exports by the existing `docs/*` filter.

Rebuild the runtime PNG and Godot manifest from the repository root with Node.js and ImageMagick 7.

```sh
node tools/visual/pack_cinder_bomber_parts.mjs
```
