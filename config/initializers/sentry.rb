Sentry.init do |config|
  config.dsn = ENV['SENTRY_DSN']
  config.traces_sample_rate = ENV.fetch('SENTRY_TRACES_SAMPLE_RATE', '0.1').to_f
  config.profiles_sample_rate = ENV.fetch('SENTRY_PROFILES_SAMPLE_RATE', '0.1').to_f
  config.enabled_environments = ['staging', 'production']
  # Keeps request bodies, cookies and IP addresses out of events. Currentable adds
  # the signed-in user's id, which is enough to find them without sending an email.
  config.send_default_pii = false
  config.breadcrumbs_logger = [:active_support_logger, :http_logger]
end
