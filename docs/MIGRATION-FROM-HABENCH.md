# Migration from habench → dbench-harness

**dbench-harness** is the HA experiment harness (not a benchmark). Public
archives remain at [dbench.cn](https://dbench.cn).

## Code / build

| Old | New |
|-----|-----|
| `com.github.habench:habench` | `cn.dbench:dbench-harness` |
| `com.github.habench.Habench` | `cn.dbench.harness.DbenchHarness` |
| `habench.jar` | `dbench-harness.jar` |
| `HABENCH_*` | `DBENCH_*` |
| `-Dhabench.*` | `-Ddbench.*` |
| `HAB_*` (lab shorthand) | `DBENCH_*` |

## Lab hosts

Re-install HA / cgroup / lab-start bundles (defaults changed):

| Old | New |
|-----|-----|
| `/data/fyx/habench` | `/data/fyx/dbench-harness` |
| `/sys/fs/cgroup/habench` | `/sys/fs/cgroup/dbench` |
| `/tmp/habench-lab.lock` | `/tmp/dbench-harness-lab.lock` |

```bash
# Example: re-push HA node scripts
python3 scripts/ha-node/install_bundle.py \
  --remote-dir /data/fyx/dbench-harness \
  --with-lab-start --with-cgroup ...
```

Optional: keep a symlink while cutting over:

```bash
ln -sfn /data/fyx/dbench-harness /data/fyx/habench
```

Update experiment YAML `injectCommand` / `recoverCommand` paths and any
systemd/cron wrappers that still point at the old directory or env names.
