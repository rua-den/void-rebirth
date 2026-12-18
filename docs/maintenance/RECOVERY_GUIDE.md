# Recover an original W2 branch

The owner's external archive is `D:/stu/void-rebirth-recovery/20261218-1555`. Keep this directory with the owner. The [inventory](BRANCH_INVENTORY.csv) records the original name, exact commit and bundle ref. Archived heads remain available even if a GitHub link later stops resolving.

| File or directory | Purpose |
|---|---|
| `backup/void-rebirth-all-refs.bundle` | Full Git history and named original heads. SHA-256 `241f058546bdb529b1d179620cfee26bcbe6992e178ebb89f083f1eefac6e885` |
| `backup/independent-restore` | Restored Git repository, all 207 branch heads checked against `refs.tsv`, strict fsck exit 0 |
| `verified/` | Reconciled audit, graph and exact allowlists. Earlier draft exports outside this directory are ineligible. |
| `ci-artifacts/` | 183 original ZIPs keyed by artifact ID, 1,152,808,044 bytes. All digests matched GitHub. Names and run metadata are in the two root `actions_artifacts*.json` files. |
| `evidence/` | Separate media, proof drivers, design and Wiki archives with SHA256SUMS |
| `cleanup/logs/` | Guard decisions and per-batch receipts |

The bundle also retains auxiliary local refs. Only the 207 original remote heads in `refs.tsv` define the recovery set. Never mirror-push the backup. Do not publish local archival tags or private logs.

## Restore safely in PowerShell

Run from a Git checkout. Choose an unused output path and change the sample name to any exact original branch in the CSV.

```powershell
$root = 'D:/stu/void-rebirth-recovery/20261218-1555'
$bundle = "$root/backup/void-rebirth-all-refs.bundle"
if ((Get-FileHash -LiteralPath $bundle -Algorithm SHA256).Hash -ne '241f058546bdb529b1d179620cfee26bcbe6992e178ebb89f083f1eefac6e885') { throw 'Unexpected bundle digest' }
git bundle verify $bundle
if ($LASTEXITCODE) { throw 'Bundle verification failed' }
$name = 'feature/v101-w2-bugfix-playtest'
$dest = "$root/restore-example"
$line = Get-Content "$root/refs.tsv" | Where-Object { ($_ -split "\s+")[1] -ceq "refs/heads/$name" }
if (@($line).Count -ne 1 -or (Test-Path -LiteralPath $dest)) { throw 'Check ref and destination' }
git clone --no-checkout --branch $name $bundle $dest
if ($LASTEXITCODE) { throw 'Restore failed' }
$sha = ($line -split "\s+")[0]
if ((git -C $dest rev-parse HEAD) -ne $sha) { throw 'Unexpected restored commit' }
git -C $dest fsck --full --strict
if ($LASTEXITCODE) { throw 'Object verification failed' }
git -C $dest switch --detach $sha
```

This creates a separate local checkout. Review its diff against the current development tip before bringing any files back. A remote restoration requires an explicitly chosen vacant ref and owner authorization.

## Retirement rule

First preserve and independently restore the exact head. Account for functional deltas, evidence, CI dependencies and open work. Exclude stable, protected, changed or active refs. Check PRs and jobs again, preview the allowlist and use explicit atomic deletion with an expected SHA for every ref. After each batch, refresh the remote count, verify stable and development SHAs, recovery and smoke results. Stop on any mismatch. Never treat the old allowlists as authority for future cleanup.
