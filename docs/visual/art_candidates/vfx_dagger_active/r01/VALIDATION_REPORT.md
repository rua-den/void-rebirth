# Verification

Pinned VOID Production Art v3.4 at main `04761928f20d847de56c902ccd579ecd0ae5971d`; source projection dev `2c60371d8a960e60fdf294a39571361044039f90`.

Canonical packer validates three contiguous unique RGBA8 cells per cue, ≤2048² atlas, ≥4px source padding, same pivot/anchor/scale within each cue. Structural and --publish validators repack the exact atlas and verify all byte receipts. Source keyframes are independently generated and normalized SHA-256 differ within every cue. No new gameplay plumbing. Exact live cue alignment/animation/readability, owner approval, Windows/iGPU and runtime integration NOT_RUN at sealing.
