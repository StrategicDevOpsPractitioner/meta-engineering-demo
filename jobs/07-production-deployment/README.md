# Step 7: Production deployment

**Book:** Part I, "Example Meta-Engineering harness", the paragraph after the
Step 6 listing ("The remainder of this workflow would then proceed...").
The book describes this step but has no listing for it, so this job is new.

**Code:** job `deploy-production` in
[`.github/workflows/3-deployment.yml`](../../.github/workflows/3-deployment.yml).

## What it does
Once staging passes, the job waits for a human to approve the `production`
environment. That person should read the staging smoke-test log first. After
approval it applies the same Terraform to production with the production
deployer role.

## What you need
| Name | Kind | Why |
|---|---|---|
| `AWS_PROD_DEPLOYER_ROLE_ARN` | variable | Apply to production |
| `TF_STATE_BUCKET` | variable | Production state |
| `production` environment with required reviewers | GitHub environment | The human approval gate, and the production role only trusts this environment |

## Things to know
- Required reviewers on environments need a public repository. On the Free,
  Pro and Team plans they don't work on private repositories at all (only
  GitHub Enterprise has them there). Without them, this job runs straight after
  staging with no pause, so don't run this workflow until the gate is in place.
- If you're the only reviewer, leave **Prevent self-review** off, or you won't
  be able to approve your own deployment.
