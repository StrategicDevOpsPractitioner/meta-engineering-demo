# Step 1: Trigger

**Book:** Part I, "Example Meta-Engineering harness", Step 1.

**Code:** the `on:` block and the `if:` on job `terraform-agent` in
[`.github/workflows/1-trigger-to-pr.yml`](../../.github/workflows/1-trigger-to-pr.yml),
plus the issue form in
[`.github/ISSUE_TEMPLATE/infrastructure-request.yml`](../../.github/ISSUE_TEMPLATE/infrastructure-request.yml).

## What it does
A human writes down their intent as an Issue. Nothing happens until someone
with triage (or higher) access adds the `terraform-build` label. That label is
the trigger, which means only trusted people can start the agent, even on a
public repository where anyone can open an Issue.

## What you need
- The `terraform-build` label in your repository (see the top-level README, "Set up GitHub").
- Everything Step 2 needs, because the label starts Step 2 straight away.

## Try it
Open an Issue with the "Infrastructure request" form, for example
"New private subnets are required in order to host a Redis cache", then add the
`terraform-build` label. Watch the "1. Intent to Pull Request" run in the Actions tab.
