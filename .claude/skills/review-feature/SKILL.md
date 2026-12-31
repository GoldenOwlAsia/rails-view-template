---
name: review-feature
description: Compare a finished feature with its plan in docs/plans and report what is missing, what was added and what was never verified, then have reviewer-agent check the code. Use when a feature built from a plan is ready to hand over, or when the user asks whether the work matches the plan. Read-only apart from the plan file. Not for writing the plan (plan-feature), not for building or fixing (implement-feature), and not for a change that never had a plan — dispatch reviewer-agent for that.
---

Review: $ARGUMENTS (default: the newest plan in `docs/plans` with `Status: approved`)

Report what you find. Do not fix the code: a reviewer who edits is reviewing their own
work.

## 1. Collect both sides

- The plan. Name the file you picked, so a wrong guess is caught early. If the user named
  one that is not `approved`, say so first. If none is approved, or several could match
  this work, ask which one.
- The change, counting work that is not committed yet:

```sh
git diff --stat $(git merge-base origin/develop HEAD)
git status --short
```

## 2. Compare

- **Missing** — a task or file in the plan with nothing in the diff.
- **Extra** — a file in the diff that no task lists. It may well be right; it still needs a
  reason.
- **Different** — built another way than the plan or a ruling says.
- **Ticked but not true** — open the file. A checkbox is a claim.

## 3. Check the code

Dispatch `reviewer-agent` with the diff and the sections that apply: Architecture always,
Database for a schema or query change, Security for auth, admin, uploads or permissions.

For views, go through `.claude/rules/views-forms.md` and `turbo.md` yourself: the 422, an
input for each required attribute, the empty state. Use `accessibility-review` when the
change adds a page.

## 4. Verify

Run the plan's Verify commands and paste the output. Something that was not run is reported
as not run, never as passing.

## 5. Report

Findings first, worst first, each with file:line and how it fails. Then the deviations, then
the commands and their results. Add the deviations to the plan under `## Deviations` with
the reason for each. Set `Status: done` only when nothing is missing and every command
passed.
