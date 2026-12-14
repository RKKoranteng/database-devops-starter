#!/usr/bin/env bash
# Creates or updates the 12 database-devops-starter issues in the existing repo.
# If an issue with the exact same title already exists (open or closed),
# its description is replaced with the one below instead of creating a duplicate.
# Requires: GitHub CLI (gh), authenticated with `gh auth login`.
# Usage:    ./create-issues.sh            # create/update
#           DRY_RUN=1 ./create-issues.sh  # preview only, changes nothing
set -euo pipefail

REPO="RKKoranteng/database-devops-starter"
DRY_RUN="${DRY_RUN:-0}"

# Load existing issues once as "number<TAB>title" lines.
EXISTING="$(gh issue list --repo "$REPO" --state all --limit 1000 \
  --json number,title --jq '.[] | "\(.number)\t\(.title)"')"

find_issue() {
  local title="$1" num t
  while IFS=$'\t' read -r num t; do
    [[ "$t" == "$title" ]] && { echo "$num"; return; }
  done <<< "$EXISTING"
  return 0
}

issue() {
  local title="$1" body="$2" num
  num="$(find_issue "$title")"
  if [[ -n "$num" ]]; then
    if [[ "$DRY_RUN" == "1" ]]; then
      echo "  would update #$num: $title"
    else
      gh issue edit "$num" --repo "$REPO" --body "$body" >/dev/null
      echo "  updated #$num: $title"
    fi
  else
    if [[ "$DRY_RUN" == "1" ]]; then
      echo "  would create: $title"
    else
      gh issue create --repo "$REPO" --title "$title" --body "$body" >/dev/null
      echo "  created: $title"
    fi
  fi
}

issue "Set up repo structure and sample database project" "$(cat <<'EOF'
**Target:** Week 1 (Nov 2–8)

## Goal
Give teams a clean, copyable starting point organized by capability.

## Tasks
- [ ] Create folders: `pipelines/validate`, `pipelines/deploy`, `pipelines/rollback`, `metrics/dora`, `drills/restore`, `drift/`, `changelog/`
- [ ] Add a sample Liquibase changelog (PostgreSQL by default) with 2–3 small changesets, each with a rollback
- [ ] Add `liquibase.properties.example` (no secrets)
- [ ] Add a starter README with purpose, folder map, and quick start
- [ ] Enable the Template repository setting
- [ ] Add LICENSE and CONTRIBUTING.md

## Acceptance criteria
"Use this template" produces a working copy with no secrets and a README that explains each folder.
EOF
)"

issue "PR validation pipeline: ephemeral DB + update/rollback/update" "$(cat <<'EOF'
**Target:** Week 1 (Nov 2–8) · **DORA:** lead time, change failure rate

## Goal
Prove every migration applies and rolls back cleanly before merge, with no DBA in the loop.

## Tasks
- [ ] Trigger the workflow on pull requests that touch `changelog/**`
- [ ] Start a PostgreSQL service container
- [ ] Run `liquibase update`, then `rollback-count`, then `update`
- [ ] Add an optional unit test step (pgTAP; note tSQLt and utPLSQL for other engines)
- [ ] Post a short summary to the PR

## Acceptance criteria
A PR with a broken migration or a missing rollback fails the check. A clean PR passes in under 5 minutes.
EOF
)"

issue "Lint and policy checks for risky migration patterns" "$(cat <<'EOF'
**Target:** Week 1 (Nov 2–8) · **DORA:** change failure rate, lead time

## Goal
Catch risky changes automatically so human review is reserved for real risk.

## Tasks
- [ ] Add SQL linting to the PR validation workflow
- [ ] Flag table-locking ALTERs, dropped columns or tables, missing indexes on foreign keys, and changesets without a rollback
- [ ] Output a `risk-level` (low or high) for later jobs to use
- [ ] Document how to add or disable rules

## Acceptance criteria
A sample risky changeset is flagged high and a sample safe one is flagged low.
EOF
)"

issue "Risk-based DBA review routing" "$(cat <<'EOF'
**Target:** Week 2 (Nov 9–15) · **DORA:** lead time

## Goal
Move DBAs from gatekeepers to reviewers of only the changes automation flags.

## Tasks
- [ ] Apply a `needs-dba-review` label to the PR when `risk-level` is high
- [ ] Require DBA approval only on flagged PRs (CODEOWNERS or a required check)
- [ ] Let low-risk PRs merge with standard team review
- [ ] Add a README section explaining the routing

## Acceptance criteria
A high-risk PR is blocked without DBA approval and a low-risk PR is not.
EOF
)"

issue "Deploy and promote pipeline (dev -> staging -> prod)" "$(cat <<'EOF'
**Target:** Week 2 (Nov 9–15) · **DORA:** deployment frequency

## Goal
Ship every merged change through each environment automatically, one small batch at a time.

## Tasks
- [ ] Trigger the workflow on merge to `main`
- [ ] Use GitHub environments with per-environment secrets and an approval step on prod
- [ ] Run `liquibase tag` before each prod deploy so rollbacks are clean
- [ ] Record the deploy outcome as a GitHub deployment status

## Acceptance criteria
A merged PR reaches prod with one approval click and a Liquibase tag.
EOF
)"

issue "Scheduled release-train deploy option" "$(cat <<'EOF'
**Target:** Week 2 (Nov 9–15) · **DORA:** deployment frequency

## Goal
Support large shared databases where deploying every merge on its own isn't practical.

## Tasks
- [ ] Add an optional scheduled workflow (for example, 3 times per weekday) that deploys whatever is merged and ready
- [ ] Skip the run when there are no pending changesets
- [ ] Document when to choose release trains over per-merge deploys

## Acceptance criteria
A scheduled run deploys pending changes and does nothing cleanly when there are none.
EOF
)"

issue "One-click rollback workflow" "$(cat <<'EOF'
**Target:** Week 3 (Nov 16–22) · **DORA:** time to restore

## Goal
Make recovery a routine, recorded deployment instead of a manual hack.

## Tasks
- [ ] Add a manually triggered workflow with environment and target tag as inputs
- [ ] Run `liquibase rollback <tag>`
- [ ] Capture the incident start time and record the restore time
- [ ] Add a README runbook covering when and how to roll back

## Acceptance criteria
Rolling staging back to the previous tag works from the Actions UI and logs both the incident start and restore times.
EOF
)"

issue "Capture DORA events from deploy and rollback workflows" "$(cat <<'EOF'
**Target:** Week 3 (Nov 16–22) · **DORA:** all four metrics

## Goal
Record the raw data needed for all four DORA metrics automatically.

## Tasks
- [ ] Define an event schema: commit SHA, first commit time, deploy time, environment, outcome, and incident start and restore times
- [ ] Emit an event from the deploy and rollback workflows
- [ ] Store events, starting simple (a JSON file on a metrics branch or a small table)
- [ ] Document what counts as a failed change and how teams can customize it

## Acceptance criteria
Every prod deploy and rollback produces one event with all fields filled in.
EOF
)"

issue "DORA metrics calculation and report" "$(cat <<'EOF'
**Target:** Week 3 (Nov 16–22) · **DORA:** all four metrics

## Goal
Turn the captured events into the four metrics so teams can review them monthly.

## Tasks
- [ ] Add a scheduled job that computes deployment frequency, lead time, change failure rate, and time to restore
- [ ] Publish a Markdown report (as a job summary, a committed file, or both)
- [ ] Include 30- and 90-day trends
- [ ] Note in the docs that the metrics measure the system and should never be used to rank individuals

## Acceptance criteria
The report shows all four metrics calculated from sample events.
EOF
)"

issue "Nightly schema drift detection" "$(cat <<'EOF'
**Target:** Week 4 (Nov 23–29) · **DORA:** change failure rate

## Goal
Catch out-of-band production changes that bypass the pipeline.

## Tasks
- [ ] Add a scheduled workflow that runs `liquibase diff` against source control
- [ ] Open or update an issue when drift is found
- [ ] Document how to bring drifted changes back into source control

## Acceptance criteria
A manual change made in staging is detected and reported on the next run.
EOF
)"

issue "Scheduled restore drill" "$(cat <<'EOF'
**Target:** Week 4 (Nov 23–29), stretch goal · **DORA:** time to restore

## Goal
Know the real recovery time before an outage tests it.

## Tasks
- [ ] Restore a backup or point-in-time copy to a scratch instance
- [ ] Time the restore and run a smoke query
- [ ] Record the result as a metrics event
- [ ] Document how this varies by engine and cloud provider

## Acceptance criteria
The drill runs on schedule and reports how long the restore took.
EOF
)"

issue "Docs and v1.0 release" "$(cat <<'EOF'
**Target:** Week 4 (Nov 23–29)

## Goal
Make the template easy to adopt and launch it alongside the DORA for DBAs post.

## Tasks
- [ ] Write a README quick start: use the template, set secrets, open a first PR, run a first deploy
- [ ] Add a guide for switching engines (SQL Server, Oracle, MySQL)
- [ ] Add an architecture diagram of the pipelines
- [ ] Tag `v1.0.0` with release notes
- [ ] Link the repo from https://rkkoranteng.com/posts/dora-for-dbas/ and link the post from the README
- [ ] Add repo topics

## Acceptance criteria
A new user can go from the template to a first validated PR by following the README alone.
EOF
)"

echo "Done: 12 issues checked in $REPO"