# Step 5: Human approval

**Book:** Part I, "Example Meta-Engineering harness", Step 5.

**Code:** none. This step is a repository setting.

## Set it up
In **Settings > Rules > Rulesets** (or **Settings > Branches**), protect `main`:
- Require a pull request before merging, with at least one approval.
- Require these status checks to pass: `Gate: Linters, Static Security & Self-Correction`,
  `Harness: Generate Speculative Plan` and `Agent: Security Inspector (Speculative)`.
- Restrict who can approve to people who really understand what they're reviewing
  (for example with a CODEOWNERS file for `terraform/`).

## Things to know
- The PR is opened by the account that owns `BOT_PAT_TOKEN`. GitHub doesn't let
  anyone approve their own PR, so if that's your personal account you won't be
  able to approve the agent's PRs yourself. A separate machine account avoids this.
- Branch rulesets on **private** repositories need a paid GitHub plan. They're
  free on public repositories.
