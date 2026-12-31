Sentry.init do |config|
  config.dsn = ENV['SENTRY_DSN']
  config.traces_sample_rate = ENV.fetch('SENTRY_TRACES_SAMPLE_RATE', '0.1').to_f
  config.profiles_sample_rate = ENV.fetch('SENTRY_PROFILES_SAMPLE_RATE', '0.1').to_f
  config.enabled_environments = ['staging', 'production']
  # No cookies, request bodies or IP addresses on the event itself. Currentable
  # adds the signed-in user's id, which is enough to find them without an email.
  config.send_default_pii = false
  config.breadcrumbs_logger = [:active_support_logger, :http_logger]
  # send_default_pii does not cover breadcrumbs: the controller ones carry the
  # request params and the query string, names included.
  config.before_breadcrumb = lambda do |breadcrumb, _hint|
    data = breadcrumb.data
    if data.is_a?(Hash)
      data.delete(:params)
      data[:path] = data[:path].split('?').first if data[:path]
    end
    breadcrumb
  end
end
