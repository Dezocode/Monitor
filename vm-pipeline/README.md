# Cursor VM Bootstrap + Pipeline

**Cursor iOS / Cloud Agent → GitHub → your VM → live test output**

This module fixes the GitHub permission gap in Cursor Cloud Agents. Cloud sessions use a **read-scoped integration token** tied to one repo — they cannot `gh repo create`. Your VM runs with **your** GitHub credentials and can sync, test, and stream output live.

## One-line install (VM)

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Dezocode/Monitor/main/vm-pipeline/install.sh)"
```

After merge, use `main`. While this PR is open, install from the branch:

```bash
CURSOR_VM_INSTALL_BRANCH=cursor/vm-bootstrap-pipeline-28f7 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Dezocode/Monitor/cursor/vm-bootstrap-pipeline-28f7/vm-pipeline/install.sh)"
```

## What it installs

| Component | Purpose |
|-----------|---------|
| `cursor-vm bootstrap` | Installs `gh`, `git`, `tmux`, `jq`; logs in as **you** |
| `cursor-vm sync` | Pulls latest code pushed from Cursor |
| `cursor-vm test` | Runs tests, logs to `~/.cursor-vm/runs/` |
| `cursor-vm watch local` | Live `tail -f` of test output |
| `cursor-vm watch actions` | Live `gh run watch` for GitHub Actions |
| `cursor-vm runner` | Optional self-hosted Actions runner on your VM |

## End-to-end flow

```mermaid
sequenceDiagram
    participant iOS as Cursor iOS / Cloud Agent
    participant GH as GitHub
    participant VM as Your VM (cursor-vm)

    iOS->>GH: Push branch / open PR
    GH-->>VM: git pull / Actions trigger
    VM->>VM: cursor-vm run --watch
    VM-->>iOS: gh run watch / artifact logs
```

### Typical workflow

**On the VM (once):**

```bash
# 1. Install
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Dezocode/Monitor/main/vm-pipeline/install.sh)"

# 2. Authenticate as Dezocode (NOT the Cursor integration user)
cursor-vm bootstrap

# 3. Optional: register VM as self-hosted runner
cursor-vm runner configure Dezocode/Monitor
cursor-vm runner start
```

**After every Cursor push:**

```bash
cursor-vm run Dezocode/Monitor cursor/your-branch --watch
# or watch GitHub Actions live:
cursor-vm watch actions Dezocode/Monitor
```

## Why Cloud Agents can't create repos (and this fixes it)

| Capability | Cursor Cloud token | VM with `cursor-vm bootstrap` |
|------------|-------------------|-------------------------------|
| Token type | `ghs_` integration | Your PAT / `gh auth login` |
| Repo scope | Single selected repo | All repos you grant |
| `gh repo create` | Blocked (403) | Works |
| Push to new repo | Blocked | Works |
| Live CI output | Limited | `gh run watch` + local logs |

## Non-interactive bootstrap (CI / headless VM)

```bash
export GITHUB_TOKEN="ghp_your_pat_with_repo_and_workflow"
cursor-vm bootstrap --token "$GITHUB_TOKEN"
```

PAT scopes: `repo`, `workflow`, `read:org`, `delete_repo` (classic) or fine-grained with **Administration** + **Contents** write.

## File layout

```
vm-pipeline/
├── install.sh           # One-line install entry
├── cursor-vm            # Unified CLI
├── verify-vm.sh         # Structure + auth checks
├── lib/common.sh        # Shared config + logging
├── bootstrap/
│   ├── deps.sh          # apt/brew packages
│   ├── github.sh        # auth + permission verify
│   └── runner.sh        # self-hosted Actions runner
└── pipeline/
    ├── sync.sh          # git pull from GitHub
    ├── test.sh          # run tests, write logs
    ├── watch.sh         # live output
    └── run.sh           # sync + test + optional watch
```

## Logs and config

- Config: `~/.cursor-vm/config.env`
- Test logs: `~/.cursor-vm/runs/<timestamp>.log`
- Latest symlink: `~/.cursor-vm/runs/latest.log`

## Verify

```bash
bash vm-pipeline/verify-vm.sh
cursor-vm verify
```

## GitHub Actions

Workflow `.github/workflows/vm-pipeline.yml` runs on every push/PR. Set repo variable `CURSOR_VM_SELF_HOSTED=true` after configuring a self-hosted runner to execute tests on your VM instead of `ubuntu-latest`.
