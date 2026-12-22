# Canonical structural check

Pinned skill main 04761928f20d847de56c902ccd579ecd0ae5971d, runtime reference 6abb61ec164973bc1cbfcf1ead94b74bfeba9acf. Actual alpha>=64 occupied-pixel counts, cell bbox, signed mount transforms in texel space and estimated pre-rotation extents relative to root .32:

[
  {
    "part": "sword",
    "alpha64_bbox": [
      10,
      25,
      121,
      280
    ],
    "alpha64_count": 12752,
    "pivot_texels": [
      65,
      237
    ],
    "scale": [
      0.32,
      0.523
    ],
    "rotation": 90,
    "opaque_world_AABB_before_local_rotation": [
      11.3664,
      42.67680000000001
    ]
  }
]

Publish and local validator compare fresh repack against atlas. No native run, complete two-facing action, physical iGPU or owner visual acceptance claimed at sealing. Some families are planned only. Exact legacy skin compatibility NOT claimed; separate future intake as NEW_GEOMETRY.

Current pinned legacy reference alpha IoU 0.64754, bbox delta 22px; existing exact-route check exit 1. This tier geometry was explicitly proposed NEW_GEOMETRY, not a legacy-compatible replacement, even if the tolerance alone passes.
