---
name: create-view
description: Build or change a page in this Rails app — an index, show, new or edit template, its partials and its form — in Slim with simple_form and daisyUI, for an action that already exists. Use whenever the user wants a screen laid out, a form added or changed, a field shown, a table or an empty state, even if they only say "the page". Not for a reusable piece with variants (create-component), not for a missing route or controller action (create-controller), and not for an accessibility audit (accessibility-review).
---

Page: $ARGUMENTS

If the action behind the page does not exist, start with `create-controller`. If the
page is one layer of a larger feature, use `implement-feature`.

## 1. Read the closest page first

`app/views/admin/users` covers index, show, new and edit; `app/views/devise` covers
the signed-out pages. Copy the structure, not only the classes.

Then check what the controller hands over. Under `Crudable`, `@users`, `@user`, `@q`
and `@pagy` are already set. A page that needs more gets it from the controller, a
query or a presenter, never from a query in the template: `spec/architecture_spec.rb`
fails on `.where(`, `.find_by` and `.pluck(` there.

## 2. Decide where each piece goes

| Piece | Where |
| --- | --- |
| markup for this page only | the template |
| markup shared by two pages of one resource | a partial beside them, like `_form` |
| markup with variants, or reused across resources | a component — `create-component` |
| a value formatted for display | a helper |
| figures combined from several sources | a presenter |
| behaviour in the browser | Turbo first, then a Stimulus controller |

## 3. Write it

`.claude/rules/views-forms.md`, `turbo.md` and `frontend.md` hold the conventions.
Claude Code loads them when you open a template; if they are not in your context, read
them first. What gets missed most:

- `simple_form_for` for every form, with `search_form_for` for a Ransack filter only
- `t()` for new user-facing text, with the key in `config/locales/en.yml`
- an input for every attribute the model requires, or its error has nowhere to show
- a 422 when the save fails
- the empty collection, rendered at least once
- `dark:` variants, and a label or `aria-label` on every control
- flashes, which the application layout does not render

## 4. Spec it

- A form: a request spec for the valid and the invalid submission, following
  `spec/requests/admin/users_controller_spec.rb`.
- A flow the user walks through: `create-system-spec`.
- A page that only displays: a request spec that renders it, once with records and
  once without.

## 5. Verify

Run these and paste the output:

- `bundle exec rubocop <changed files>`, which covers `.slim` too
- `bin/rspec` on the specs above, plus `spec/architecture_spec.rb`
- `bundle exec slim-lint app/views app/components`
- `bundle exec i18n-tasks normalize`, then `health`, if you added a translation
- the page in a browser, in light and dark mode and at phone width — or say plainly
  that you could not check it

Report the files changed, the states you rendered, and the commands you ran.
