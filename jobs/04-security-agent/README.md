# Step 4: Security agent

**Book:** Part I, "Example Meta-Engineering harness", Step 4.

**Code:** jobs `generate-plan` and `security-agent` in
[`.github/workflows/2-pr-validation.yml`](../../.github/workflows/2-pr-validation.yml).
Feed-forward rules: [`.github/agent-rules/security-policy.md`](../../.github/agent-rules/security-policy.md).
MCP config: [`.github/mcp/aws-read-only-mcp.json`](../../.github/mcp/aws-read-only-mcp.json).

## What it does
1. **generate-plan** assumes the read-only AWS role, reads the production state
   and makes a speculative `terraform plan` of the PR against it. The plan, as
   JSON, is uploaded as an artifact. Nothing is changed in AWS.
2. **security-agent** gives the plan to Claude Code as the Security Agent. It
   checks the plan against the security policy and looks at what already exists
   in AWS through the AWS API MCP server, which runs with
   `READ_OPERATIONS_ONLY=true` on top of a read-only IAM role.
3. The agent returns structured output, `{"status": "PASS" | "FAIL", "report": "..."}`.
   The report is posted on the PR. `FAIL` (any CRITICAL finding), or no verdict
   at all, fails the job: that's the circuit-breaker that brings a human in.

## What you need
| Name | Kind | Why |
|---|---|---|
| `ANTHROPIC_API_KEY` | secret | Security Agent |
| `AWS_READONLY_ROLE_ARN` | variable | Role for the plan and the agent's AWS calls |
| `TF_STATE_BUCKET` | variable | Where the production state lives |
| `AWS_REGION` | variable (optional) | Defaults to `us-east-1` |
| Claude GitHub App | installed on the repo | As in Step 2 |

`bootstrap/aws` creates the role and the bucket for you.

## Asking the agent for a fix
If the report flags something, a reviewer with write access can comment on the
PR with an instruction that starts with `@terraform-agent`, for example
`@terraform-agent fix this by using Option A`.
[`.github/workflows/4-agent-comment-fix.yml`](../../.github/workflows/4-agent-comment-fix.yml)
then runs the Terraform Coder Agent on the PR branch with that instruction and
the PR conversation as context, and pushes its fix with `BOT_PAT_TOKEN`, so
this workflow checks the change again. It only reacts to comments on PRs (not
Issues), from people with write access, on branches in this repository.

## Things to know
- The first time round there's no production state yet, so the plan shows
  everything as new. That's expected.
- The plan is taken against **production**, because that's the environment
  the change will finally land in.
