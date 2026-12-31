---
paths:
  - "app/views/**/*.slim"
  - "app/components/**/*.slim"
  - "config/initializers/simple_form*.rb"
---

# Pages and forms

How a page is put together here. Slim conventions, components, helpers and
Stimulus are in `.claude/rules/frontend.md`; frames, streams and response codes
are in `.claude/rules/turbo.md`.

## Pages

- `app/views/admin/users` is the worked example: `index` + `_collection`, `new` and
  `edit` sharing `_form`, and `show`.
- Start an admin page with `provide(:title, '...')`, then `BreadcrumbComponent`.
  The layouts read `content_for(:title)`; without it the tab shows the default.
- Handle the empty collection. The branch is only reached with no rows, so a
  broken one survives every manual check made against seeded data. Render it once
  in a spec.
- Paginate with the nav `_collection` already uses:
  `== @pagy.series_nav(:bulma) if @pagy.pages > 1`.

## Forms

- `simple_form_for`, always. `config/initializers/simple_form_daisyui.rb` holds the
  daisyUI wrappers, so `f.input` brings the label, the error state and the inline
  message with it. `spec/architecture_spec.rb` fails on `form_with`, `form_for`
  and `form_tag`.
- The one exception is a Ransack filter: `search_form_for @q`. It is a GET that
  saves nothing, so it has no errors to show.
- `new` and `edit` own the `simple_form_for` line, because the URL and verb differ;
  the shared `_form` partial receives `f` and holds only inputs and buttons.
- Every attribute the model requires needs an input. An error on an attribute with
  no `f.input` is rendered nowhere: the form comes back looking untouched. If a
  required attribute is deliberately absent, show `f.object.errors` for it.
- The fields in the form and the list in `app/permit_params` change together. A
  field missing from the list is dropped without an error.
- Prefer a real label. The Devise pages use `label: false` with a placeholder, which
  disappears as soon as the user types; do not copy that into new forms.
- Error messages come from the model and I18n, never from a string in the template.

## User-facing text

- New text goes through `t()`, with a lazy key (`t('.email')`) in
  `config/locales/en.yml`. `.claude/rules/i18n.md` has the rest.
- Most older templates still hardcode English. Do not copy that.

## A failed save returns 422

Render the form again with `status: :unprocessable_content`. `Crudable` already
does this for `create` and `update`; an action written by hand, or a block passed
to `create` / `update`, has to do it itself. A successful save redirects.

With a 200, Turbo refuses to render the response and the user sees nothing happen.
No static check can catch this, since `render :new` is correct inside `new`, so
each form gets a request spec with invalid params that asserts the status and the
template. `spec/requests/admin/users_controller_spec.rb` is the pattern.

## Verify

- `bin/rspec spec/architecture_spec.rb` plus the request spec for the form
- `bundle exec slim-lint app/views app/components`
- `bundle exec rubocop <changed .slim files>`
