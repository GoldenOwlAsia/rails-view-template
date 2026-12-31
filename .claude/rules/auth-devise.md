---
paths:
  - "app/controllers/authentication/**/*.rb"
  - "app/views/devise/**/*.slim"
  - "config/initializers/devise.rb"
  - "config/locales/devise.en.yml"
  - "config/routes/user.rb"
  - "spec/system/authentication_spec.rb"
---

# Authentication

Devise answers who the user is; Pundit answers what they may do, and is covered in
`.claude/rules/security.md`.

## Where things are

- Controllers subclass Devise's under `Authentication::` and are wired in
  `config/routes/user.rb`. Views stay in `app/views/devise`, found through
  inheritance. Do not create `app/views/authentication`.
- The `devise` layout is assigned in the `to_prepare` block at the end of
  `config/initializers/devise.rb`. A new Devise controller needs a line there, or it
  renders in the application layout, which shows no flashes.
- `ApplicationController` runs `authenticate_user!` on every action. A public page
  opts out with `skip_before_action :authenticate_user!`; there is no list to add
  it to.

## Routes

`devise_for` skips `registrations`, and only `GET` and `POST /users/sign_up` are
added back. So there is no account edit, update or cancel route:
`edit_user_users_sign_up_path`, which `RegistrationsController` mentions, does not
exist. Add the route before building on that code.

## Behaviour to know

- **Confirmation is required.** `User` is `:confirmable`, so a new account cannot
  sign in until it is confirmed. The factory sets `confirmed_at`; a user built any
  other way in a spec needs it too. Creating one also sends an email, and changing
  an email address waits for confirmation (`reconfirmable`).
- **`:lockable`, `:timeoutable` and `:trackable` are off.** The unlock views exist
  but nothing links to them.
- **Where sign-in lands** depends on the role, in
  `SessionsController#after_sign_in_path_for`: employees go to `root_path`, admins
  and super admins to `admin_root_path`. OAuth sign-in does not pass through that
  controller.
- **OAuth matches by email.** `OmniauthCallbacksController` looks for the provider
  and uid, then falls back to the email. That trusts the provider to have verified
  the address, so check that it does before adding one.
- **Passwords** go through `PasswordValidator` as well as Devise's length check. Use
  one that satisfies both in specs: `Password123@`.
- **Failed forms return 422** and redirects use 303, from `config.responder` in the
  initializer. Do not set statuses in the subclasses.

## Changing it

- Permit extra fields with `devise_parameter_sanitizer`. This is the one place that
  does not use `app/permit_params`.
- Devise's text lives in `config/locales/devise.en.yml`, which `i18n-tasks` reads.
- Keep the reset and confirmation responses the same whether or not the account
  exists, if you turn on `config.paranoid`. It is off today, so both reveal it.
- Dispatch `reviewer-agent` (read-only, Security section) over any change here.

## Verify

- `bin/rspec spec/system/authentication_spec.rb`
- `bin/rails routes -g users`
- `bundle exec brakeman --no-pager`
