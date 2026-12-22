# The harness, job by job

These folders follow the book's walkthrough of the example Meta-Engineering
harness (Part I, "Example Meta-Engineering harness"), one folder per step. Each
README tells you which file and which job or step to look at, what it needs,
and how to try it.

The code itself lives where GitHub needs it (`.github/workflows/`,
`terraform/`, `tests/`, `scripts/`), so there's only ever one copy of it.

| Step | Folder | Where the code is |
|---|---|---|
| 1. Trigger | [01-trigger](01-trigger/) | `.github/workflows/1-trigger-to-pr.yml` (`on:` block), `.github/ISSUE_TEMPLATE/infrastructure-request.yml` |
| 2. Terraform agent | [02-terraform-agent](02-terraform-agent/) | `.github/workflows/1-trigger-to-pr.yml` job `terraform-agent` |
| 3. Compute sensors | [03-compute-sensors](03-compute-sensors/) | `.github/workflows/2-pr-validation.yml` job `compute-gate` |
| 4. Security agent | [04-security-agent](04-security-agent/) | `.github/workflows/2-pr-validation.yml` jobs `generate-plan` and `security-agent` |
| 5. Human approval | [05-human-approval](05-human-approval/) | Branch protection on `main` (a setting, not code) |
| 6. Smoke tests | [06-smoke-tests](06-smoke-tests/) | `.github/workflows/3-deployment.yml` job `deploy-staging`, `tests/Go/` |
| 7. Production | [07-production-deployment](07-production-deployment/) | `.github/workflows/3-deployment.yml` job `deploy-production` |
