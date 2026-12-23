# Structural verification

Pinned 04761928f20d847de56c902ccd579ecd0ae5971d canonical pack_asset.py, validate_handoff.py and --publish gate. 9 distinct 128×128 RGBA8 cells, actual source hashes/derived hashes, correct contiguous indices and 4px margins. Confirmed existing tier-one anchor contract and same real renderer hooks, not actual tier-two/three item binding. Actual stage/camera, owner, full cadence, Windows iGPU and runtime promotion NOT_RUN at sealing.

R03 changes only the late flight cell (same shared surface/anchors/lifetime); all other eight raster frame SHA256 are identical to R02. One new ImageGen edit uses previous late flight as reference; source hash receipt above.
