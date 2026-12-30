---
paths:
  - "app/views/**/*.slim"
  - "app/controllers/**/*.rb"
  - "app/frontend/**/*.js"
---

# Turbo

Both entrypoints import `@hotwired/turbo-rails`, so Drive handles every link and
form unless it is told not to. The app has no `turbo_frame_tag` and no
`.turbo_stream` template yet: whoever adds the first one is setting the pattern.

## Response codes

| Outcome | Response |
| --- | --- |
| Saved | a redirect |
| Invalid | render the form with `status: :unprocessable_content` |
| Partial update | a `.turbo_stream` template |

A form submission answered with a plain 200 is an error to Turbo: it logs "Form
responses must redirect to another location" and leaves the page as it was.

The plain 302 that `Crudable` sends is fine from a form or a `data-turbo-method`
link: turbo-rails submits PATCH, PUT and DELETE as a POST with `_method`, and a
browser follows that with a GET. A `fetch` you write yourself with a real DELETE is
different — it repeats the DELETE on the redirect target — so answer it with
`status: :see_other`.

## `data: { turbo: false }`

The admin user forms, sign-in, sign-up, the OAuth buttons and both "Log out"
buttons carry it. OAuth needs it, because the redirect leaves the site and Turbo's
fetch cannot follow it. The rest is existing practice rather than a requirement: on a
new form leave it out, and return the codes above.

## Frames

- A frame response must contain a `turbo_frame_tag` with the same id, or Turbo
  replaces the frame with "Content missing".
- `data-turbo-frame` naming an id that is not on the page falls back to a normal
  visit, silently. The filter in `admin/users/index.slim` targets `search`, which
  does not exist, so it works as a full visit rather than a frame update.
- A link inside a frame stays inside it. One that leaves the page needs
  `data: { turbo_frame: '_top' }`, as `BreadcrumbComponent` has.
- `only_turbo_stream_for` checks for a Turbo *Frame* request, despite its name, and
  answers anything else with 400.

## Streams

- `Crudable#destroy` offers `format.turbo_stream`, and no `destroy.turbo_stream`
  template exists. A delete sent through Turbo removes the record and returns 204,
  so the page does not change. Add the template, or set `data: { turbo: false }`,
  before adding a delete button.
- `crud_to modal_form: true` renders `reform` on a failed save. No `reform` template
  exists either; the first modal form has to add one.
- Give every element a stream targets a stable id, with `dom_id(record)`.
- After a replacement, focus is on a node that is gone. Move it deliberately — see
  the `accessibility-review` skill.

## Stimulus under Turbo

Controllers connect and disconnect as Turbo swaps the DOM, and the page never
reloads between visits. `.claude/rules/frontend.md` covers the teardown this needs.

## Testing

A request spec covers status codes, redirects and stream bodies: pass
`headers: { 'Accept' => 'text/vnd.turbo-stream.html' }`, or `'Turbo-Frame' => 'id'`
for a frame. System specs run on `:rack_test` with no JavaScript, so they cannot
show that a frame or stream updated the page. Say so instead of implying it.
