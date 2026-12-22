# Original source

Built-in ImageGen synthetic artwork for this original project. No third-party game pixels; original prompt in prompt.md. Normalization: cleared only near-transparent residual alpha 1–3 before alpha bounds, uniform Lanczos downsample, transparent centered canvas, no stretch, vector replacement, or painted shadow. Master files retained outside Git. Exact source SHA-256 and measured normalization per part:

```json
{
  "icon": {
    "source_sha256": "9f0d1a3b7ebc0bdd8d6db78e6b92df1f84a006536ad7bae029dd7443bc3de91d",
    "raw_size": [
      1199,
      1312
    ],
    "alpha_noise_floor": 4,
    "crop": [
      75,
      116,
      1121,
      1218
    ],
    "normalized_bbox": [
      14,
      12,
      113,
      116
    ],
    "uniform_scale": 0.09437386569872959,
    "size": [
      99,
      104
    ],
    "pivot_px": [
      64,
      64
    ]
  },
  "chest_shell": {
    "source_sha256": "a6042919c8c6db7fe376170bef08313a564cbd4c22d030c805bd348216c9355e",
    "raw_size": [
      1024,
      1536
    ],
    "alpha_noise_floor": 4,
    "crop": [
      156,
      305,
      845,
      1297
    ],
    "normalized_bbox": [
      28,
      12,
      100,
      116
    ],
    "uniform_scale": 0.10483870967741936,
    "size": [
      72,
      104
    ],
    "pivot_px": [
      64,
      64
    ],
    "fit_world": [
      45.0,
      65.0
    ],
    "scale": [
      0.625,
      0.625
    ],
    "mount": "chest"
  }
}
```
