# W2 integration matrix

The [inventory](BRANCH_INVENTORY.csv) resolves source abbreviations to full original heads. Integration identifies the commit retaining the behavior or adding the new check. An em dash marks an external archive or intake. Inherited and superseded entries describe the source decision. The [validation report](VALIDATION_REPORT.md) records which suites actually ran and distinguishes controlled checks from product play.

| Feature | Source branch | Source commit | Integration method | Integration commit | Test coverage | Outcome | Limitation |
|---|---|---|---|---|---|---|---|
| Profile protection | `codex/mvp-profile` | `c7d6932128` | Keep current quarantine, backup and unknown-version behavior | 9fb66ec | F07, F13, F15 | Superseded, see validation | Local F07 timeout |
| Old earned save | `qa/w2-45ce-to-7fa-earned-predecessor` | `0a4c1f6479` | Run original writer 45ceac24 with reader overlay | 8e8aaa9 | Producer JUnit and cold bridge | PASS, 95 producer assertions, files unchanged | Controlled save |
| Prior cold evidence | `proof/v101-w2-predecessor-cold-7fa15ad` | `f40df4431f` | Archive original pinned driver | 9fb66ec | Legacy receipts and independent cold replay | Retained outside product | Old pinned hashes cannot attest a new pair |
| Prior cold evidence | `proof/v101-w2-predecessor-cold-1c6e7f7` | `13a9345108` | Archive original pinned driver | 9fb66ec | Legacy receipts and independent cold replay | Retained outside product | Old pinned hashes cannot attest a new pair |
| Base loadout | `feature/v101-w2-canonical-starter-source` | `910b314ba3` | Keep 4 identical paths | 9fb66ec | Owner playtest and startup | PASS | Equip from Pack before starting |
| Equipment and stats | `feature/v101-w1-battle-equipment` | `d534902bcf` | Preserve W1 boundaries and W2 overrides | 9fb66ec | W1 persistence, W2 primary stats | Inherited | W1 mastery remains separate |
| Fixed tick, regeneration, death and retry | `feature/v101-w2-base-loop` | `ada6b2a30f` | Retain shared host, 2 HP per 60 active ticks | 9fb66ec | Battle Core and W2 owner playtest | Inherited | No wall-clock healing |
| Weapon content and delivery | `feature/v101-w2-integration` | `c7dce32e12` | Preserve registered five-family content | 9fb66ec | Locked melee, projectile trace, skill panel | PASS for focused playtest and panel | No class skills |
| Edge trajectories and target loss | `proof/v101-w2-group2-post-art-f5` | `6426ba30e5` | Run isolated overlay with recovered MAIN_SCRIPT constant | 9fb66ec | Group 2 GUT on reward alias | PASS 8/8, 684 assertions | Scratch adaptation only |
| Earned mastery dependencies | `feature/v101-w2-dependency-mastery-producer` | `b2bd6ffaad` | Keep newer adapter and single producer | f05e347 | Earned runtime and Lv5/Lv8 | Superseded | Frozen non-career lines |
| Accepted-action ownership | `feature/v101-w2-mastery-reward-producer` | `333f17c37b` | Retain earned path, extend environmental and Dagger tests | 7c1059c, c22ca69 | Lethal step, airborne Wand swap, Warden multi-hit | PASS | Seeded combat prerequisites |
| Quality and affixes | `feature/v101-w2-loot-quality` | `bc42433401` | Carry forward Bronze/Silver/Gold and 0/1/2 new affixes | 9fb66ec | Loot quality and item contract | Inherited | Never reroll old items |
| Currency and drops | `feature/v101-w2-character-wallet` | `cb3fef03ba` | Keep private balances and one receipt | 9fb66ec | Wallet and reward pipeline | Inherited | Organic pacing still open |
| Pack 30 and Stash 24 | `feature/v101-w2-pack-stash-acceptance` | `af0d4f5c96` | Keep split capacities, compare and full-Pack loss | 9fb66ec | Pack, stash and inventory acceptance | Inherited | Existing profiles keep ownership |
| Salvage | `feature/v101-w2-pack-salvage-confirm` | `80b8ba7d9c` | Keep confirmed atomic removal and exact payout | 9fb66ec | Pack salvage and inventory acceptance | Inherited | Menu action only |
| Rank I view | `feature/v101-w2-rank1-status-view` | `ddf8adb7dd` | Keep 7 identical paths | 9fb66ec | Rank I acceptance | PASS | Preview only |
| One-confirm advancement | `feature/v101-w2-first-advancement-transaction` | `287ab88bbf` | Retain feb06fa and add second-store rejection | 7c1059c | Stale quote, rollback, refund, reopen | PASS | Level 30 and durable boss clear |
| Rank I menu | `feature/v101-w2-first-advancement-menu-fixture` | `5ab24ecc13` | Use 71f78ce and 4dba7f8 earned menu | 9fb66ec | Picker cancel and normal route | PASS | No fixture exposed in product |
| Own-turn Slingshot | `proof/w2-g10-slingshot-inherited-left-9bbb8a4` | `9ba850479a` | Rig and test identical at base | 9fb66ec | Opposite starts, intercept, release, swap, death | PASS | G10 visuals still open |
| Slingshot direction | `qa/w2-slingshot-own-turn-focused` | `94f1be9580` | Reject typed-array regression, retain original evidence | 847536d | Visible weapon kit | PASS, including target crossing | No unapproved weapon or recoil art |
| Dagger contacts | `review/v101-w2-dagger-contact-cues` | `1ff70fe733` | Use later scoped contact and cancellation | c0cf859 | Visible kit and Group 2 | PASS | Existing art gates apply |
| Sunedge and Emberwood | `review/w1-r02-live` | `321237d284` | Use four identical R02 PNGs at production paths | 2659c9f | Blob and equipment checks | PASS | No QA registrations |
| Original sprites | `codex/stickerman-sprites` | `37049ed4c6` | Archive and retain locked body | 9fb66ec | Current base lock and polish | Superseded | Prototype art excluded |
| Animation feed | `codex/void-animation-feed` | `343e11024a` | Use current projection and lifecycle | 9fb66ec | F14/F15 and polish | Superseded | No second visual pipeline |
| Historical rig | `codex/void-stickerman-rig` | `2c67807c15` | Retain current live rig | 9fb66ec | Visible kit and native flows | Superseded | Historical proportions excluded |
| Atlas lab | `feature/warrior-atlas-gear-lab` | `b12657dbd6` | Port editor-only viewer and guard missing argument | 5f84eef | Headless self-test and 720p render | PASS | OS drag/drop NOT_RUN |
| Wooden Slingshot R01 | `art/production-assets` | `5f14c9c819` | Retain review-only intake separately | — | Provenance check | KEEP | No approved held art or icon |
| Fit references | `docs/v101-w2-g10-fit-handoff` | `1f59d9e320` | Archive phase and registration handoff | — | Source inspection | Archived | No art promotion |
| Core references | `art/visual-concept-lock-v1` | `e24d2ba89b` | Retain references outside runtime | 7238b61 | SHA-256 manifest | PASS | Design references only |
| Art validation | `chore/void-production-art-v3` | `912f2f72dd` | Keep contained skill history | 9fb66ec | Ancestry | Contained | No skill changes |
| Rebuild proposal | `test/milo-production-art-rebuild` | `f03f9d2c94` | Recover reference set, preserve proposed tooling externally | 7238b61 | Three reference digests | PASS | Existing production validators remain |
| W2 plan and decision sequence | `review/w1-live-swap-windows` | `c9301fb873` | Restore dated decision history from 9173938 | 7238b61 | Compare latest entries to earned path | Reconciled | Earlier open questions are historical |
| Wiki and offline guide | `docs/wiki-w2-player-guide-7fa15ad` | `b04fea1b0a` | Reconcile launch and development links | 7238b61 | Markdown and offline HTML | Restored | No separate GitHub Wiki |
| Organic pacing | `docs/v101-w2-organic-xp-pacing` | `6400060847` | Restore pacing notes | 7238b61 | Check Wave 10 receipts | HOLD | No new tuning |
| Team workflow | `docs/void-dot-workflow-v3` | `d80b0fe9d1` | Keep proposal archived, align live instructions | defc2a7 | AGENTS and roadmap | Reconciled | No remote retry branches |
| Fixture callers | `work/v101-w2-fixture-callers-45ceac24` | `e97a69f885` | 10 identical paths, keep unconditional isolated +20 checks | 9fb66ec | Playtest composition | PASS | Historical argument guard obsolete |
| Trial reward suite | `proof/v101-w2-canonical-candidate` | `aa33537703` | Retain one existing registration | 9fb66ec | Suite manifest | Present once | No old workflow copied |
| Cadence | `proof/v101-w2-cadence-matrix` | `ec74a2ad86` | Adapt to registered shared-host regression | 5f84eef | 10 actions, 16 timing conditions, 192 ticks | PASS | Live F5 proof tracked separately |
| Cold Wave 1 | `work/w2-g6-controlled-wave1-proof-9bbb8a4` | `a2c12a4b37` | Archive control evidence | — | Artifact 17202773029 | Historical Linux | No physical iGPU claim |
| Fresh launch | `work/w2-g6-fresh-start-9bbb8a4-run` | `1ebc04878a` | Archive companion proof | — | Artifact 17205111884 | Historical Linux | No organic pacing claim |
| Organic Wave 10 | `qa/w2-organic-wave10-single-9bbb8a4` | `ee0e4e1ba5` | Archive failed launch receipts | — | 17205783099 and 17207496765 | HOLD | No valid organic run |
