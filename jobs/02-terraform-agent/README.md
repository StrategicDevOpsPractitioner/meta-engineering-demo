# Step 2: Terraform agent

**Book:** Part I, "Example Meta-Engineering harness", Step 2.

**Code:** job `terraform-agent` in
[`.github/workflows/1-trigger-to-pr.yml`](../../.github/workflows/1-trigger-to-pr.yml).
Feed-forward rules: [`.github/agent-rules/aws-networking.md`](../../.github/agent-rules/aws-networking.md).
MCP config: [`.github/mcp/terraform-mcp.json`](../../.github/mcp/terraform-mcp.json).

## What it does
1. Creates the branch `feat/issue-<number>`.
2. Runs Claude Code (through `anthropics/claude-code-action@v1`) as the
   Terraform Coder Agent. It reads the Issue and the networking rules, and edits
   files under `terraform/`. It gets Terraform Registry schemas from HashiCorp's
   Terraform MCP server and has **no AWS credentials at all**.
3. Commits only `terraform/`, pushes the branch and opens a Pull Request that
   closes the Issue.

## What you need
| Name | Kind | Why |
|---|---|---|
| `ANTHROPIC_API_KEY` | secret | Runs the agent |
| `BOT_PAT_TOKEN` | secret | Pushes the branch and opens the PR, so that Step 3 is triggered |
| Claude GitHub App | installed on the repo | `claude-code-action` exchanges the job's OIDC token for an app token |

## Things to know
- `--max-turns 30` caps how many back-and-forth turns the agent gets (each
  file read or edit is a turn), so a confused agent can't run up a big bill.
- Re-labelling the Issue re-runs the agent and replaces the branch.
- The agent's job ends at a PR. It never merges anything.
