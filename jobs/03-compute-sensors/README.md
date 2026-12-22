# Step 3: Compute sensors

**Book:** Part I, "Example Meta-Engineering harness", Step 3.

**Code:** job `compute-gate` in
[`.github/workflows/2-pr-validation.yml`](../../.github/workflows/2-pr-validation.yml).
Sensor configs: [`.tflint.hcl`](../../.tflint.hcl), [`.checkov.yaml`](../../.checkov.yaml).

## What it does
Runs cheap, deterministic checks on every PR that touches `terraform/`:
`terraform fmt`, `terraform validate`, TFLint (with the AWS ruleset) and Checkov.
If any of them fail, the Terraform Coder Agent gets the log
(`logs/sensor_errors.log`) and tries to fix the code. The fix is pushed back to
the PR branch with `BOT_PAT_TOKEN`, which starts a fresh run of this workflow
to check the fix.

To stop a doom-loop, the agent gets at most `MAX_AUTO_FIX_COMMITS` (3) goes per
PR. After that the gate just fails and waits for a human.

## What you need
| Name | Kind | Why |
|---|---|---|
| `ANTHROPIC_API_KEY` | secret | Auto-fix agent |
| `BOT_PAT_TOKEN` | secret | Pushes the fix in a way that re-triggers the workflow |
| Claude GitHub App | installed on the repo | As in Step 2 |

## Try it locally
Run `scripts/local-checks.sh` from the repository root. It runs the same
sensors (plus actionlint, ShellCheck and the Go build) without needing any
secrets.

## Things to know
- PRs from forks skip this job, because GitHub doesn't give secrets to fork PRs.
- Every Checkov skip is written next to the code it applies to, with its reason
  (`# checkov:skip=...`), so a reviewer can see it.
