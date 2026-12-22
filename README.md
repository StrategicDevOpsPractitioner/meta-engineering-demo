# Meta-Engineering demo harness

This is the companion code for **The Strategic DevOps Practitioner**. It's the
example Meta-Engineering harness from Part I of the book, as a real repository
you can clone and run, rather than code you'd have to copy off the page.

The book is still the guide. It walks you through the harness step by step and
explains *why* each piece is there. This repository is the *how*. The
[`jobs/`](jobs/) folder follows the book's steps one by one and points you at
the exact file and job for each.

> **A straw-man, not a template.** Just like in the book, this is an example
> to learn from and experiment with. It deploys real (small) AWS resources and
> runs real agents that cost real money. Please read
> [Costs](#costs) and [Security notes](#security-notes) before you switch it on.

## What it does

```
Issue + "terraform-build" label
  └─ 1-trigger-to-pr.yml   Steps 1–2  Terraform Coder Agent writes Terraform and opens a PR
       └─ 2-pr-validation.yml   Steps 3–4  fmt / validate / TFLint / Checkov (agent auto-fixes failures)
                                           speculative plan → Security Agent report on the PR
               (a reviewer can comment "@terraform-agent ..." to ask for a change: 4-agent-comment-fix.yml)
            └─ human review and merge      Step 5
                 └─ 3-deployment.yml   Steps 6–7  apply to staging → Terratest smoke tests
                                                  → Jev classifies failures (self-heal or escalate)
                                                  → human approves → apply to production
```

## Repository layout

```
├── .github/
│   ├── workflows/                  # THE HARNESS (orchestration pipeline)
│   │   ├── 1-trigger-to-pr.yml     # Steps 1–2
│   │   ├── 2-pr-validation.yml     # Steps 3–4
│   │   ├── 3-deployment.yml        # Steps 6–7
│   │   └── 4-agent-comment-fix.yml # "@terraform-agent ..." comments on a PR
│   ├── ISSUE_TEMPLATE/
│   │   └── infrastructure-request.yml
│   ├── agent-rules/                # FEED-FORWARD CONTROLS
│   │   ├── aws-networking.md       # Coder Agent's architecture rules
│   │   └── security-policy.md      # Security Agent's rules (with Rule IDs)
│   └── mcp/                        # INTERFACE CONTRACTS (MCP server configs)
│       ├── terraform-mcp.json      # HashiCorp Terraform MCP server (Registry schemas)
│       └── aws-read-only-mcp.json  # AWS API MCP server, read-only mode
├── .devcontainer/                  # Codespaces setup with every tool preinstalled
├── bootstrap/aws/                  # One-off setup: OIDC provider, IAM roles, state bucket
├── jobs/                           # The book's steps, one README each
├── scripts/                        # IDP utility scripts + local checks
├── tests/Go/                       # Terratest smoke tests
├── terraform/                      # THE DELIVERABLE (network for a 2-tier app)
├── .checkov.yaml                   # Computational sensor: Checkov
└── .tflint.hcl                     # Computational sensor: TFLint
```

## Before you start

You'll need:

- A **GitHub organisation or account** to hold your copy (fork it, or use it as a template).
- An **AWS account** where you're allowed to create IAM roles, a VPC and an S3 bucket.
  A sandbox account is ideal.
- An **Anthropic API key** for the two agents.
- Optional: a **TypeSafe API key** for Jev, and a **webhook** (for example Slack) for on-call alerts.
- A **GitHub Codespace** to work in (see below). Nothing needs installing on your own machine.

## Work in GitHub Codespaces

Everything in this guide runs in a [GitHub Codespace](https://docs.github.com/codespaces):
a cloud development machine in your browser, so it works the same on any laptop. The
[`.devcontainer/`](.devcontainer/) folder sets it up with every tool already
installed, at the same versions the workflows use: Terraform, TFLint, Checkov,
actionlint, ShellCheck, Go, the AWS CLI, the GitHub CLI and jq.

1. Make your own copy of this repository: **Use this template > Create a new repository**.
2. In your copy, click **Code > Codespaces > Create codespace on main**.
3. Wait a few minutes the first time while it builds. When the terminal says
   *All set*, run `scripts/local-checks.sh` to check everything works.

When `.devcontainer/` changes on main later (for example, a tool version bump),
pull the change into your codespace first and then rebuild it. **Rebuild
Container** rebuilds from the files already in your codespace and doesn't
fetch anything from GitHub:

```bash
git pull
```

then press Ctrl+Shift+P (Cmd+Shift+P on a Mac) and choose
**Codespaces: Rebuild Container**.

Personal GitHub accounts get a free monthly Codespaces allowance (see
[Codespaces billing](https://docs.github.com/billing/managing-billing-for-your-products/managing-billing-for-github-codespaces/about-billing-for-github-codespaces)).
Stop your codespace when you're not using it (it also stops itself after 30
minutes idle). If your copy belongs to an organisation, an organisation owner
may need to enable Codespaces first, under **Organisation settings > Codespaces**.

You can use the same container on your own machine with VS Code's
**Dev Containers: Reopen in Container**, if you have Docker.

## Secrets and variables: the full list

Everything the workflows read is listed here. Set them under
**Settings > Secrets and variables > Actions** in your repository: secrets on
the **Secrets** tab, variables on the **Variables** tab. Repository level is
the simplest, and it's the one to use if your organisation is on the GitHub
Free plan and the repository is private: on Free, organisation secrets and
variables only reach public repositories, so a private repository simply won't
see them (the workflows' "Check Required Secrets" step will tell you they're
missing). On a paid plan you can set them at organisation level instead
(**Organisation settings > Secrets and variables > Actions**) and give your
repository access.

### Secrets

| Name | Required? | Used by | What it is |
|---|---|---|---|
| `ANTHROPIC_API_KEY` | Yes | Workflows 1, 2 and 4 | API key for Claude Code (Coder Agent, auto-fix and Security Agent) |
| `BOT_PAT_TOKEN` | Yes | Workflows 1, 2 and 4 | GitHub token that pushes agent branches and opens agent PRs |
| `JEV_API_KEY` | Optional | Workflow 3 | TypeSafe API key for Jev's failure classification |
| `ONCALL_WEBHOOK_URL` | Optional | Workflow 3 | Webhook that receives escalations |

**`ANTHROPIC_API_KEY`**
1. Sign in at [console.anthropic.com](https://console.anthropic.com) and add credit (Settings > Billing).
2. Go to **Settings > API keys > Create key**. A dedicated workspace with a spend
   limit is a good idea, so a runaway agent can't surprise you.
3. Save it as the repository secret `ANTHROPIC_API_KEY`.

**`BOT_PAT_TOKEN`**

Why it's needed: anything a workflow does with its built-in `GITHUB_TOKEN`
never triggers another workflow. The agent's PR has to trigger workflow 2, and
the auto-fix push has to trigger workflow 2 again, so both use this token instead.

1. Ideally, create a separate GitHub **machine account** (for example
   `yourorg-terraform-bot`). The PRs it opens are authored by that account,
   which matters because GitHub won't let you approve a PR you authored
   yourself. If you use your own account, you'll need someone else to approve
   every agent PR.
   - If the repository belongs to an **organisation**, invite the machine
     account as an organisation **member** (**Organisation settings > People >
     Invite member**) and give it **Write** access to the repository. Being an
     outside collaborator on the repository isn't enough: a fine-grained token
     can only choose an organisation as its resource owner if the account is a
     member, and outside collaborators' tokens can't reach private
     repositories.
   - If the repository belongs to a personal account, add the machine account
     as a collaborator (**Settings > Collaborators > Add people**).
   - Either way, sign in as the machine account and **accept the invitation**
     (it arrives by email and at github.com/notifications) before you create
     the token, or the organisation won't appear in the token's resource owner
     list.
2. If the repository belongs to an organisation, make sure the organisation
   allows fine-grained tokens: **Organisation settings > Personal access tokens > Settings**.
3. Signed in as the machine account, go to **Settings > Developer settings >
   Personal access tokens > Fine-grained tokens > Generate new token**:
   - **Resource owner:** your organisation (or account)
   - **Repository access:** Only select repositories > your repository
   - **Repository permissions:** Contents: **Read and write**, Pull requests: **Read and write**
     (Metadata: Read-only is added automatically)
   - **Expiration:** your choice. Put a reminder in your calendar to rotate it.
4. **Approve the token (organisations only).** Most organisations require
   approval for fine-grained tokens, and this is the step that's easiest to
   miss. An organisation owner opens **Organisation settings > Personal access
   tokens > Pending requests** and approves the bot's token. **Until it's
   approved, the token doesn't work at all.** The symptom is workflow 1
   failing at its checkout step with a `403` error on the repository URL.
5. Save it as the repository secret `BOT_PAT_TOKEN`.

A GitHub App token (for example via `actions/create-github-app-token`) works
just as well if you prefer not to have a machine account. Swap it in wherever
the workflows use `secrets.BOT_PAT_TOKEN`.

**`JEV_API_KEY`** (optional)
1. Get an API key from [TypeSafe](https://typesafe.ai), the makers of Jev.
2. Save it as the repository secret `JEV_API_KEY`.

Without it the classification step fails softly, and every smoke-test failure
escalates to a human. Nothing else breaks.

**`ONCALL_WEBHOOK_URL`** (optional)

Any webhook that accepts a JSON body like `{"text": "..."}`. For Slack, create an
[incoming webhook](https://api.slack.com/messaging/webhooks) for your on-call
channel and save its URL as the repository secret `ONCALL_WEBHOOK_URL`. Without
it, escalations show up as a warning in the job log instead.

### Variables

Set these as **repository** variables too. Just like secrets, organisation
variables don't reach private repositories on the GitHub Free plan, and the
workflows' "Check Required Variables" step will report them as missing.

| Name | Required? | Used by | Example value | Where it comes from |
|---|---|---|---|---|
| `AWS_REGION` | Optional | Workflows 2 and 3 | `us-east-1` (the default) | Your choice. Must match the bootstrap's `aws_region` |
| `CLAUDE_MODEL` | Optional | Workflows 1, 2 and 4 | `claude-sonnet-5-5` (the default) | The Claude model every agent uses. Only set it if you want a different one |
| `TF_STATE_BUCKET` | Yes | Workflows 2 and 3 | `myorg-sdp-tfstate` | Bootstrap output |
| `AWS_READONLY_ROLE_ARN` | Yes | Workflow 2 | `arn:aws:iam::111122223333:role/GitHubActions-AWSNetworkReadOnlyAccess` | Bootstrap output |
| `AWS_STAGING_DEPLOYER_ROLE_ARN` | Yes | Workflow 3 | `arn:aws:iam::111122223333:role/GitHubActions-AWSStagingDeployer` | Bootstrap output |
| `AWS_PROD_DEPLOYER_ROLE_ARN` | Yes | Workflow 3 | `arn:aws:iam::111122223333:role/GitHubActions-AWSProductionDeployer` | Bootstrap output |
| `VAULT_ADDR` | Optional | Workflow 3 | `https://vault.example.com` | Only if you use HashiCorp Vault |
| `VAULT_ROLE` | Optional | Workflow 3 | `meta-engineering-demo` | A Vault JWT auth role bound to your repository |

There are **no AWS access keys** anywhere. The workflows use GitHub's OIDC
tokens to assume short-lived IAM roles, and each role only trusts the exact
event or environment it's meant for.

## Set up AWS (once)

The [`bootstrap/aws`](bootstrap/aws/) folder creates everything the workflows
need in AWS: the GitHub OIDC identity provider, a private, versioned S3 bucket
for Terraform state, and three IAM roles.

| Role | Trusted for | Can do |
|---|---|---|
| `GitHubActions-AWSNetworkReadOnlyAccess` | `pull_request` runs of your repository | Describe network, KMS, logs and IAM; read state |
| `GitHubActions-AWSStagingDeployer` | Jobs in your `staging` environment | Manage the network resources; read and write staging state |
| `GitHubActions-AWSProductionDeployer` | Jobs in your `production` environment | Same, for production |

From the terminal in your codespace, sign in to AWS with an identity that has
administrator rights in your sandbox account. `aws login` uses your AWS
console sign-in, so no access keys are needed:

```bash
aws login --remote
```

It prints a link. Open it, sign in to the AWS console, and paste the code it
shows back into the terminal. Then make the temporary credentials available
to Terraform:

```bash
eval "$(aws configure export-credentials --format env)"
aws sts get-caller-identity   # check you're in the right account
```

Now run the bootstrap:

```bash
cd bootstrap/aws
terraform init
terraform apply \
  -var="github_owner=YOUR-GITHUB-OWNER" \
  -var="github_repo=YOUR-REPO-NAME" \
  -var="github_sub_prefix=YOUR-SUB-PREFIX" \
  -var="state_bucket_name=a-globally-unique-bucket-name" \
  -var="aws_region=us-east-1"
```

Pick whichever `aws_region` suits you. Make a note of it: the `AWS_REGION`
variable must match it, and you'll need it again when you tear down.

`github_owner` and `github_repo` are **not** your own name. Copy them from
your repository's URL, exactly as they appear there (capital letters
included, because AWS compares them case-sensitively):

```
https://github.com/StrategicDevOpsPractitioner/meta-engineering-demo
                   └──────── github_owner ────┘ └── github_repo ───┘
```

So for that repository it's `github_owner=StrategicDevOpsPractitioner` and
`github_repo=meta-engineering-demo`. If your copy lives in your personal
account, `github_owner` is your GitHub username.

`github_sub_prefix` is how GitHub names your repository in the OIDC token
it gives each workflow run. Repositories created after 15 July 2026 use
GitHub's *immutable subject* format, which adds two numeric IDs: one for the
owner and one for the repository. It's still one value, and you don't look the
numbers up separately: ask GitHub for the whole thing. In your codespace's
terminal:

```bash
gh api repos/YOUR-GITHUB-OWNER/YOUR-REPO-NAME/actions/oidc/customization/sub --jq .sub_claim_prefix
```

It prints one line like this, with your own names and numbers:

```text
repo:YOUR-GITHUB-OWNER@123456789/YOUR-REPO-NAME@987654321
                       ^^^^^^^^^                ^^^^^^^^^
                       owner ID                 repository ID
```

Paste that whole line in as `github_sub_prefix`, exactly as printed. It
doesn't replace `github_owner` and `github_repo`, which you still need, and
which are the plain names without numbers. A new repository always gets a new
ID, even with the same name as an old one, so run the command again for every
new copy. If the command prints
`repo:YOUR-GITHUB-OWNER/YOUR-REPO-NAME` with no `@` numbers (an older
repository), you can leave `github_sub_prefix` out.

The bootstrap writes these values into the AWS roles' trust policies, so a
mistake here means GitHub Actions can't sign in to AWS later (see
[Your first run](#your-first-run)). You can check them in the AWS console under
**IAM > Roles > (a role) > Trust relationships**: the `sub` condition should
start with exactly what the `gh api` command printed.

If your account already has the `token.actions.githubusercontent.com` identity
provider, add `-var="create_oidc_provider=false"`.

The outputs are named after the repository variables they belong in. Copy each
one into **Settings > Secrets and variables > Actions > Variables**.

The bootstrap keeps its state in `bootstrap/aws/terraform.tfstate` inside your
codespace. Git ignores it, and a codespace is deleted after a period of
inactivity, so download a copy (right-click the file in the Explorer >
**Download**) and keep it somewhere safe. You'll need it to tear the bootstrap down later.

## Set up GitHub (once)

1. **Install the Claude GitHub App** on your repository:
   [github.com/apps/claude](https://github.com/apps/claude). `claude-code-action`
   swaps each job's OIDC token for a token from this app. (If you have the
   Claude Code CLI, running `/install-github-app` does this and sets
   `ANTHROPIC_API_KEY` for you.)
2. **Add the secrets and variables** listed above.
3. **Create the label** `terraform-build` (Issues > Labels > New label), or run
   `gh label create terraform-build --description "Start the Terraform Coder Agent"`.
4. **Create two environments** under **Settings > Environments**:
   - `staging`: no protection rules needed.
   - `production`: add **Required reviewers** (the people allowed to approve
     production deployments) and limit deployment branches to `main`. To do
     that, open **Deployment branches and tags**, choose **Selected branches and
     tags**, then **Add deployment branch or tag rule** and type `main`. To check
     it's set: if a run from any other branch ever asks you to approve
     production, the rule is missing.
5. **Protect `main`**. The quickest way is to import the ready-made ruleset in
   [`.github/rulesets/protect-main.json`](.github/rulesets/protect-main.json):
   download it, then in **Settings > Rules > Rulesets** open the **New ruleset**
   dropdown, choose **Import a ruleset**, pick the file and click **Create**. It's
   already Active and lists the three checks, so you don't need to wait for them to
   appear in the picker. It sets required approvals to 0 (see below for why); raise
   it if more people work on the repo. Then refresh a PR with a red check to see
   "Merging is blocked".

   To build it by hand instead (Settings > Rules > Rulesets > New branch ruleset), set
   **Enforcement status** to **Active**: a new ruleset starts as Disabled, and a
   disabled ruleset blocks nothing. Under **Target branches**, choose **Add target >
   Include default branch**. Then tick:
   - **Require a pull request before merging.** If you're the only maintainer, set
     **Required approvals** to 0: GitHub never lets you approve your own PR, and
     PRs you open (or that Claude opens for you) count as yours. The required
     checks below still block a bad change. With more people, set it to 1.
   - **Require status checks to pass**. Click **Add checks**, type the start of
     each name below and pick it (they're the job names in workflow 2, and they
     only appear once workflow 2 has run on a PR):
     - `Gate: Linters, Static Security & Self-Correction`
     - `Harness: Generate Speculative Plan`
     - `Agent: Security Inspector (Speculative)`

   Workflow 2 runs on every PR. If a PR doesn't touch `terraform/`, its jobs are
   skipped, and GitHub counts a skipped check as passed, so README-only PRs stay
   mergeable. A Terraform change can't slip through that way: if an earlier job
   fails, the later ones are skipped, but the failed one stays red. (Without the
   ruleset, a red check only marks a PR as failed; it doesn't stop a merge.)
6. **Check Actions is allowed** to run the actions these workflows use
   (Settings > Actions > General). If your organisation only allows selected
   actions, allow: `actions/*`, `anthropics/claude-code-action`,
   `hashicorp/setup-terraform`, `terraform-linters/setup-tflint`,
   `aws-actions/configure-aws-credentials`, `astral-sh/setup-uv` and `cachix/jev-action`.

**The human gate needs a public repository.** On GitHub's Free, Pro and Team
plans, required reviewers only work on public repositories
([GitHub docs](https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments#required-reviewers)),
so paying for a plan doesn't give a private repository the approval step. (Only
GitHub Enterprise does.) Workflows 1 and 2 work fine in a private repository,
but please don't run workflow 3 until the repository is public, otherwise
there's nothing stopping it going straight to production.

If you're the only reviewer, leave **Prevent self-review** switched off on the
`production` environment, or you won't be able to approve your own deployment.

## Your first run

1. Open an Issue with the **Infrastructure request** form, for example
   *"New private subnets are required in order to host a Redis cache"*.
2. Add the `terraform-build` label. Workflow 1 runs, and a PR appears a few minutes later.
3. Workflow 2 runs on the PR: sensors, maybe an auto-fix, then the Security
   Agent's report as a PR comment.
4. Review and merge. Workflow 3 deploys to staging, runs the smoke tests, and
   waits for a `production` reviewer.

The very first deployment builds the whole baseline network in staging and
production, not just the change.

If workflow 1 fails at **Checkout** with a `403` on the repository URL, the
bot's token is almost certainly still waiting for approval. See step 4 of
[`BOT_PAT_TOKEN`](#secrets-and-variables-the-full-list) above.

If workflow 2 or 3 fails at an **Assume AWS ... Role** step with
`Not authorized to perform sts:AssumeRoleWithWebIdentity`, the role's trust
policy doesn't match your repository. Usually `github_sub_prefix` was missing
(so the roles expect `repo:OWNER/REPO` but GitHub sends the immutable form
with `@` numbers), or `github_owner` or `github_repo` was wrong. Check the role's **Trust relationships**
in the IAM console, then run the bootstrap's `terraform apply` again with the
right values (it updates the roles in place). For the staging and production
roles, also check that your environments are called exactly `staging` and
`production`.

## Rehearse a smoke-test failure

Everything passing is lovely, but the self-healing and escalation steps in
workflow 3 only run when a smoke test fails. You can rehearse both in staging
without weakening anything in AWS. Go to **Actions > 3. Deployment Pipeline >
Run workflow**, keep the branch as `main`, and pick a value for
**simulate_smoke_failure**:

| Value | What it does | What should happen |
|---|---|---|
| `none` (default) | A normal deployment. | As in your first run. |
| `expired-token` | The first smoke-test run uses a deliberately broken AWS session token. | Jev classifies the failure as `EXPIRED_TEST_TOKEN`, the harness refreshes the credentials and retries, the retry passes, and the run moves on to the production approval. **Reject it there**, as there's nothing new to deploy. |
| `policy-violation` | Turns on a test that always fails with a (clearly labelled) policy-violation message. | Jev classifies it as something other than a token problem, the on-call webhook is called (or a warning is logged if you haven't set one), and the **Smoke Test Gate** fails the job. Production never starts. |

You need the `JEV_API_KEY` secret for either rehearsal. Without it, the Jev
step fails, and every smoke-test failure escalates, which is the safe default.
If Jev is unsure (below 85% confidence that it's a token problem), the
`expired-token` rehearsal escalates too, which is also by design.

## Run the checks

`scripts/local-checks.sh` runs everything that doesn't need AWS, GitHub or an
API key: actionlint, ShellCheck, the MCP JSON, `terraform fmt` and `validate`,
TFLint, Checkov and a compile of the Go tests. Run it in your codespace before
every push.

Outside a codespace it needs `actionlint`, `shellcheck`, `terraform` (1.10+), `tflint`, `checkov`, `go` and `jq` on your PATH.

## Costs

- **GitHub Actions minutes.** Free for public repositories on GitHub-hosted
  runners. Private repositories on GitHub Free get a monthly allowance (2,000
  minutes at the time of writing).
- **Anthropic API.** Each agent run is capped with `--max-turns`, but it still
  costs money. Every agent is pinned to Claude Sonnet (`claude-sonnet-5-5`),
  which costs much less than Claude Code's default of Opus and copes well with
  this size of Terraform. To use another model, set the `CLAUDE_MODEL`
  variable. Set a spend limit on the workspace your key belongs to, too.
- **AWS.** VPCs, subnets, route tables and security groups are free. Each
  environment has one KMS key (about $1 a month) and VPC flow logs in
  CloudWatch (pennies for an idle VPC). The state bucket costs next to nothing.
- **Jev.** See TypeSafe's pricing.

## Tearing it down

For each environment (`staging`, then `prod`), from your codespace, after
signing in to AWS as in [Set up AWS](#set-up-aws-once). Replace `YOUR_REGION`
with your `AWS_REGION` variable (`us-east-1` if you never set one), and use
the same region everywhere:

```bash
cd terraform
terraform init -reconfigure \
  -backend-config="bucket=YOUR_STATE_BUCKET" \
  -backend-config="key=network/staging.tfstate" \
  -backend-config="region=YOUR_REGION"
terraform destroy -var-file=environments/staging.tfvars -var="aws_region=YOUR_REGION"
```

Read the plan before you type `yes`. It should destroy every resource in that
environment, a few dozen of them. If it plans to destroy nothing or only a
handful, or says objects were "deleted outside of Terraform", stop and check
the region: Terraform is looking in the wrong place, and would happily forget
resources that are still running (and billing) somewhere else.

Then empty the state bucket, including old versions (the S3 console's
**Empty** button does both), and run `terraform destroy` in `bootstrap/aws`
with the same `-var` values you used to create it, `aws_region` included.

## Security notes

- **Only trusted people start the agents.** Anyone can open an Issue on a public
  repository, but only people with triage access or above can add the label.
  Even so, the Issue text goes into the agent's prompt, so read an Issue before
  you label it.
- **The Coder Agent has no AWS credentials.** It can only edit files, and the
  workflow only commits `terraform/`.
- **The Security Agent is read-only twice over:** a read-only IAM role, and the
  AWS MCP server's `READ_OPERATIONS_ONLY` mode.
- **PRs from forks** that change `terraform/` fail the gate with a clear message,
  because GitHub doesn't give secrets to fork PRs.
- **Pin your actions.** The workflows use major-version tags (`@v7`) to stay
  readable. For production use, pin each action to a full commit SHA.

## What has and hasn't been tested

Tested locally (see `scripts/local-checks.sh`):
- All four workflows pass actionlint, including ShellCheck on every `run:` block.
- The Terraform passes `fmt`, `validate`, TFLint (AWS ruleset) and Checkov with no failures.
- The bootstrap Terraform passes the same checks.
- The sensor step really does flag a formatting error and a Checkov violation.
- The smoke-test step writes the Jev state file when the tests fail.
- The Go smoke tests compile and pass `go vet`.
- Both IDP scripts were run against mock servers, including their failure paths.
- The AWS API MCP server starts and lists its tools with the config in `.github/mcp/`.

Proven in real GitHub Actions runs against a real AWS account (December 2026):
- The end-to-end chain: label > PR > validation > merge > staging > production,
  including the human approval (and a rejection) on `production`.
- The Coder agent opening a PR from an issue, and the Security Agent's structured
  verdict on that PR.
- The comment-to-fix loop: an `@terraform-agent` comment on a PR made the agent push a fix,
  and validation ran again and passed.
- The auto-fix loop in workflow 2: a missing rule description (Checkov) and bad
  formatting made the agent push a corrected commit, and the re-run passed.
- The Security Agent blocking a PR: a default route from the database subnets to
  the internet gateway passed every linter and Checkov, but the agent returned
  `FAIL` for SEC-01, citing what it read from the live AWS account, and the
  security gate failed the check.
- `terraform plan` and `apply`, the IAM role permissions, and the smoke tests
  against live AWS, in staging and production.
- Both Jev paths, using the `simulate_smoke_failure` rehearsal:
  - `expired-token`: Jev chose `EXPIRED_TEST_TOKEN` above the 0.85 threshold, the
    harness refreshed the AWS credentials, the retry passed, and the run carried on
    to the production approval.
  - `policy-violation`: Jev didn't pick a token problem, so the retry was skipped,
    the escalation step ran and the Smoke Test Gate stopped the run before production.

Not yet proven live:
- Paging a real on-call webhook. The rehearsals ran without `ONCALL_WEBHOOK_URL`,
  so the escalation step only logged a warning.
- The Vault part of the token refresh, because no Vault was set up.
- A retry that fails again after the token refresh.
- Whether the agents call the Terraform MCP server inside Actions. It's configured
  and allowed, but the run logs don't show tool calls. (The Security Agent's
  reports quote live AWS details, so the AWS MCP server is clearly working.)

## Licence

The code in this repository is released under the [MIT License](LICENSE). The book itself is not covered by this licence.
