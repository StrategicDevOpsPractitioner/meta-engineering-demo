# Step 6: Smoke tests (and the Jev self-heal)

**Book:** Part I, "Example Meta-Engineering harness", Step 6.

**Code:** job `deploy-staging` in
[`.github/workflows/3-deployment.yml`](../../.github/workflows/3-deployment.yml),
the Terratest suite in [`tests/Go/`](../../tests/Go/), and the IDP scripts in
[`scripts/`](../../scripts/).

## What it does
1. Applies the merged Terraform to **staging** with the staging deployer role.
2. Runs the Terratest smoke tests. They read the Terraform outputs and check the
   live AWS configuration:
   - the web subnet can reach the database subnet (same VPC, database security
     group admits the database port from the web security group, and the web
     group may send to it);
   - the database subnet cannot reach the internet (its route table only has
     the local route, and its security group has no egress rules).
   These are configuration checks. They don't start any EC2 instances.
3. If the tests fail, Jev (TypeSafe's "System One" model) classifies the
   failure. If Jev says `EXPIRED_TEST_TOKEN` with probability 0.85 or more, the
   job refreshes its credentials (`scripts/idp-refresh-vault-token.sh`) and
   runs the tests again.
4. Otherwise, or if the retry fails too, it pages the on-call Platform
   Engineers (`scripts/notify-oncall-platform-team.sh`) and the
   **Smoke Test Gate** step fails the job.

## What you need
| Name | Kind | Why |
|---|---|---|
| `AWS_STAGING_DEPLOYER_ROLE_ARN` | variable | Apply to staging, run the tests, refresh credentials |
| `TF_STATE_BUCKET` | variable | Staging state |
| `JEV_API_KEY` | secret (optional) | Failure classification. Without it, every failure escalates |
| `ONCALL_WEBHOOK_URL` | secret (optional) | Where escalations go. Without it, the job log gets a warning instead |
| `VAULT_ADDR`, `VAULT_ROLE` | variables (optional) | Only if you also want a Vault token refreshed |
| `staging` environment | GitHub environment | The staging role only trusts jobs in this environment |

## Running without Jev
You don't need to change any code. Just don't set the `JEV_API_KEY` secret.
The "Classify Failure Cause via Jev action" step then fails softly (it has
`continue-on-error`), the run summary says Jev didn't return a verdict, the
retry is skipped, and every smoke test failure is escalated. The "Smoke Test
Gate" step still fails the job, so production never starts.
