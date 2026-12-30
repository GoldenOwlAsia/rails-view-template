# Deployment

## Environment variables

These environment variables affect how the app functions when deployed in production.

- `RAILS_DISABLE_SSL` - Disable HSTS and secure cookies
- `RAILS_ENV` **REQUIRED** - "production"
- `RAILS_MAX_THREADS` - Number of threads per Puma process (default: 5)
- `SECRET_KEY_BASE` **REQUIRED** - Unique, secret key used to encrypt and sign cookies and other sensitive data
- `SENTRY_DSN` - Sentry project DSN. Errors are reported from staging and production only, and not at all when this is blank
- `SENTRY_PROFILES_SAMPLE_RATE` - Share of traced requests that are also profiled, 0 to 1 (default: 0.1)
- `SENTRY_RELEASE` - Version shown on each Sentry event, usually the commit SHA. The Docker image has no `.git` to read it from, so set it at deploy time
- `SENTRY_TRACES_SAMPLE_RATE` - Share of requests and jobs that are traced, 0 to 1 (default: 0.1)
- `WEB_CONCURRENCY` - Number of Puma processes (default: number of CPUs)
