---
name: plan-feature
description: Write an implementation plan for a feature in this Rails app to docs/plans and stop for approval — the layers, the files, the authorization rule, the specs, and the decisions taken along the way. Use when the user asks for a plan, a breakdown or a design before code, or when a feature is large or unclear enough that building it straight away would be guessing. Not for writing the code (implement-feature), not for checking finished work against a plan (review-feature), and not for a change that fits in one layer.
---

Plan: $ARGUMENTS

The output is one file in `docs/plans`, and no code. It has to stand on its own: whoever
builds from it may not have this conversation.

## 1. Explore

Do Phase 1 of `implement-feature`: find the closest existing feature, read it end to end,
and list the layers the work needs. For a large or unclear feature, dispatch
`reviewer-agent` (read-only, Architecture section) and work from its answer.

Look up facts yourself. Ask the user only for decisions, with a recommendation for each.

## 2. Write the file

`docs/plans/<yyyy-mm-dd>-<feature>.md`:

```markdown
# <Feature>

Status: draft

## Goal

What changes for the user, and what is out of scope.

## Rulings

- <decision> — <why, and what was rejected>

## Authorization

Who may do what, and the policy that enforces it.

## Tasks

### Task 1: <name>

- [ ] New: `path/to/file.rb`
- [ ] Edit: `path/to/other.rb` — <what changes>
- [ ] Spec: `spec/path_spec.rb` — <what it asserts>

## Verify

The commands from AGENTS.md that apply.
```

- `Status` is `draft` until the user approves, then `approved`, which `implement-feature`
  needs before it starts. `review-feature` sets `done`.
- Order the tasks as `implement-feature` builds them, backend first, each one small enough
  to verify before the next.
- List every file, including documentation and configuration. A file changed later that is
  not listed counts as a deviation.
- Write a ruling down when it is made. A plan that mentions rulings it does not contain is
  worse than one with none.

## 3. Stop for approval

Give the user the path, the rulings and anything still open, then wait. When they approve,
set `Status: approved` and hand over to `implement-feature`. If they change something,
update the file first; the conversation is not the record.

Committing the plan is the user's to do. Remind them: an uncommitted plan is lost with the
working tree.
