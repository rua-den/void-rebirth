# V0.9.8 Windows handoff — implementation-agent evidence recheck

**Decision: RETAIN V0.9.8; GO for bounded Windows functionality, HOLD V1.0 pending physical GPU/device acceptance and integration.** The approved V1 target is hardware-accelerated Windows on the RTX A1000, not playable CPU software rendering. No software fallback optimization, art change or clock change is recommended based on this proxy alone.

Reviewed remote lab HEAD `d939c8225786ec14faf1ba3367f126b3b5b31f0f`, main `029915647a2eb513ce675f76816e5087f088eeca` (111 ahead, 0 behind, main ancestor). From handoff `0c32a60295c02c640a72317fcd20315882290c39` to this review head: 13 commits, only review/handoff files. Exact tested Windows source remains `0c32a60295c02c640a72317fcd20315882290c39`; V0.9.8 implementation `9eface988f2f76f03e344130ab045959dd6e5181`. No new runtime inputs. No open integration PR.

## Recomputed raw Farm data

Source: [Warrior CSV](software-farm-warrior-frames.csv), [Mage CSV](software-farm-mage-frames.csv), [start/end metadata](software-farm-summary-full.json). Parsed all 1,987 per-frame records. Time = sum of frame_us / 1e6, independently agrees with final elapsed_us. FPS = frames / elapsed time. Percentiles use nearest rank (ceil(p*N), one-based); hitch count uses strictly >33.333 ms. Throughput = (last tick - metadata start tick) / elapsed time. Values below match the reported measurements to rounding.

| Class | Ink | Frames | Seconds | FPS | P95 ms | P99 ms | Max ms | Hitches | Steps/s | Fallback delta |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Warrior | ON | 391 | 60.160634 | 6.499 | 227.848 | 415.371 | 488.519 | 391 | 128.672 | 54 |
| Warrior | OFF | 398 | 60.073227 | 6.625 | 217.778 | 457.323 | 529.492 | 398 | 130.890 | 50 |
| Mage | ON | 603 | 60.013374 | 10.048 | 136.103 | 177.327 | 333.987 | 602 | 194.807 | 30 |
| Mage | OFF | 595 | 60.035691 | 9.911 | 143.004 | 247.090 | 367.263 | 594 | 192.052 | 24 |

Every sample row reports a 1920x1080 client and focused=true, all variants reach 10 live enemies and multiple Farm cycles. The virtual monitor is 1024x768. This is an external harness using the Windows export PCK, software ANGLE/Microsoft Basic Render Driver and Dummy audio, not a stock standalone EXE performance test on a physical Full HD display. The 60-second samples are shorter than the proposed 120-second device runs and are not a worst-case swarm/long soak. Within a class the same package and host were used, but classes used different physical CPU hosts. Single paired runs and opposite FPS deltas (Warrior ON about -1.9%, Mage ON about +1.4%) do not establish an ink regression. Do not disable ink or alter the authoritative clock. Both ON runs miss the 240 steps/s goal; at these FPS the existing catch-up cap is relevant, but is not a full root-cause diagnosis.

## Workflow and package cross-check

- [Windows canonical job](https://github.com/rua-den/void-rebirth/actions/runs/49332628612/job/151805673601) conclusion SUCCESS; decoded job log explicitly reports automation_verdict PASS, exit_code 0, feature_verdict BLOCKED. Its parent run is FAILURE because the separate smoke job [151805673136](https://github.com/rua-den/void-rebirth/actions/runs/49332628612/job/151805673136) hit a PowerShell ParserError before the verifier executed. Do not report the whole run as green. Later [controlled arena run](https://github.com/rua-den/void-rebirth/actions/runs/49334592912) and [standalone headless smoke run](https://github.com/rua-den/void-rebirth/actions/runs/49329923787) are SUCCESS. The earlier failed check is not a reproduced product failure. Scripted PCK equip/pose/save/relaunch is bounded evidence, not human standalone gameplay, real audio, or all 4x timing.
- [Farm workflow](https://github.com/rua-den/void-rebirth/actions/runs/49337146382) is SUCCESS for execution/evidence, not the performance criterion. GitHub artifact metadata confirms the Warrior/Mage evidence archive SHA-256 digests recorded in the Farm report; both were unexpired at review time. Per-class package/EXE/PCK hashes are recorded in the summary; ZIP/PCK differ across hosts, so no byte-identical reproducibility claim. I did not download/re-hash the archives or run a new build/engine/device test in this recheck.
- The existing `EXECUTION_SUMMARY.json` and opening of `INDEPENDENT_WINDOWS_REVIEW.md` reflect the initial native-access blocker before the subsequent VM reports. Retain them as historical evidence; read the current handoff and newer VM/arena/Farm documents for bounded Windows execution status. Native GPU/audio remains NOT_RUN throughout.

## Remaining release gates

| Criterion | Disposition |
|---|---|
| Win64 export/audit and exact standalone startup on VM | PASS, bounded |
| Windows canonical job and scripted PCK functional/lifecycle | PASS, bounded |
| Software-rendered 1080p/4x performance | FAIL on VM; not the approved GPU target |
| Physical RTX A1000 native 1080p standalone gameplay, 1x/2x/4x and ink A/B, late waves/Warden and sustained Farm | NOT_RUN / BLOCKED on hardware access |
| Human contact/death observation, real audio and standalone Windows persistence | NOT_RUN |
| Integration PR/CI, owner release approval, exact integrated-main build/test | OPEN |

**Next action:** use the existing [physical-device runbook](INDEPENDENT_WINDOWS_REVIEW.md#local-runbook-windows-powershell) with the already verified docs-only source pin. Prioritize Warrior 4x dense Farm then Mage, real 1920x1080, ink ON/OFF, audio and save/relaunch; keep the same starting state for A/B. No further VM software-rendering experiment is needed for the approved hardware-accelerated V1 foundation. Only reproducible target-device defects justify narrow changes. Do not merge or tag before the owner explicitly approves and the final integrated SHA is qualified.

Documentation/evidence recheck only. No production edit, merge, tag or branch deletion.
