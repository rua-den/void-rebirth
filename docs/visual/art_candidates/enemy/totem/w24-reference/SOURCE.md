# Abbey Totem R01 source

The six original isolated relic modules in `abbey_totem_source.png` came from ImageGen output `exec-7fa46fa9-99eb-4fdd-a577-33a0781afdaa`. SHA-256 `9360a8878bebb57f99bcf4181ae78d40f7390661dfa6e0e9983ed8329cc77753`. The source lives under the existing export-excluded `docs/*` path.

Build the texture and manifest with Node.js and ImageMagick 7.

```sh
node tools/visual/pack_totem_r01_parts.mjs
```

The six manifest names correspond to the Abbey Totem's existing root-level painters in creation order. The ward medallion uses the existing center at `(0, -40)`. The left shard is stored in its painter's local orientation so the existing negative X scale restores its painted silhouette. The original root, collision footprint and heal-pulse presentation need no changes.
