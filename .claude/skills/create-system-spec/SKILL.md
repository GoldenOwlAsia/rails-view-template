---
name: create-system-spec
description: Write a system spec (spec/system) that walks through a user flow in this Rails app with Capybara on rack_test — visit, fill in, click, see the result. Use whenever the user wants an end-to-end, feature, integration or browser-style test, or a page flow such as sign-in, a CRUD screen or being turned away from a page covered. Not for a status code, a redirect response or params on their own (a request spec), not for one component (create-component writes its spec), and not for anything that needs JavaScript, which this project has no driver for.
---

Flow: $ARGUMENTS

## 1. Check it should be a system spec

| What you want to prove | Spec |
| --- | --- |
| a person can complete a flow across pages, including where they land when turned away | `spec/system` |
| the response to one request: a status, a redirect, invalid params, a stream body | `spec/requests` |
| who may do what | `spec/policies` |
| how one component renders | `spec/components` |

System specs are the slowest of these. Cover the main path and the one failure a user
is likely to meet, and leave the combinations to the cheaper layers.

## 2. Know what the driver cannot do

`spec/supports/capybara.rb` uses `:rack_test`, which runs no JavaScript. Stimulus never
connects, and Turbo never intercepts a link or a form, so submissions are ordinary
requests. Two consequences:

- A flow that depends on a frame, a stream, a toast or a Stimulus controller cannot be
  tested here. Say so in the report. Do not write a spec that passes without exercising
  it, and do not add a driver as a side effect.
- `FlashComponent` renders with the `hidden` class and a controller reveals it.
  `rack_test` does not read stylesheets, so `have_text` finds the message, which does not
  prove that a user sees it.

## 3. Write it

`spec/system/authentication_spec.rb` is the pattern.

- `RSpec.describe 'Authentication'` or `'Admin::Users'`: a name shaped like a constant,
  because `RSpec/DescribeClass` rejects a phrase. No `type:`; the directory sets it.
- `sign_in user` to start signed in. Go through the sign-in form only when signing in is
  the flow under test.
- `create(:user)` is an employee, `create(:user, :admin)` an admin.
- Find elements the way a user does: `click_button 'Save'`, `fill_in 'First Name'`. A CSS
  class changes with the design.
- Assert what the user ends up with — the path, the text, a record that changed — and use
  `:aggregate_failures` for more than one expectation.
- Assert on something the previous page does not also show, or the spec passes without
  the click having worked.

## 4. Prove it can fail

Break the behaviour, watch the spec go red, and put it back. `.claude/rules/specs.md`
rules out a spec that would pass with the feature deleted, and this is how to know.

## 5. Verify

- `bin/rspec spec/system/<name>_spec.rb`; `node_modules` must be installed, because Vite
  builds the assets on the first render
- `bundle exec rubocop spec/system`

Report the flow covered, how you saw it fail, and anything that needs a real browser.
