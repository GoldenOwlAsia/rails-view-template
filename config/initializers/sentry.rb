Sentry.init do |config|
  config.dsn = ENV['SENTRY_DSN']
  config.traces_sample_rate = ENV.fetch('SENTRY_TRACES_SAMPLE_RATE', '0.1').to_f
  config.profiles_sample_rate = ENV.fetch('SENTRY_PROFILES_SAMPLE_RATE', '0.1').to_f
  config.enabled_environments = ['staging', 'production']
  # No cookies, request bodies or IP addresses on the event itself. Currentable
  # adds the signed-in user's id, which is enough to find them without an email.
  config.send_default_pii = false
  config.breadcrumbs_logger = [:active_support_logger, :http_logger]

  # send_default_pii does not cover breadcrumbs, spans, exception messages, or the
  # Referer and less common proxy headers. Between them they carry names, emails,
  # IP addresses and password reset tokens.
  without_query = ->(url) { url.to_s.partition('?').first }

  scrub_data = lambda do |data|
    # Cache keys are `:key` in a breadcrumb and `cache.key` in a span. Rack::Attack's
    # hold the login email and the client IP.
    data.except!(:params, :sql, :key, 'cache.key')
    # `path` is a Pathname when send_file is given one.
    [:path, :location, :url].each { |key| data[key] = without_query.call(data[key]) if data[key] }
  end

  # Sentry removes X-Forwarded-For, X-Real-Ip and Client-Ip itself. These are the
  # other names proxies and CDNs use, such as Forwarded and Cf-Connecting-Ip.
  ip_header = /(?:\A|-)(?:Ip|Ipv6|Forwarded|Forwarded-For|External-Address)\z/

  scrub_headers = lambda do |event|
    headers = event.request&.headers
    next event unless headers

    headers.reject! { |name, _value| name.match?(ip_header) }
    headers['Referer'] = without_query.call(headers['Referer']) if headers.key?('Referer')
    event
  end

  scrub_message = lambda do |message|
    message.to_s.scrub
      # PostgreSQL puts the row's values, or a piece of the query, on these lines.
      .sub(/\n(?:DETAIL|CONTEXT|LINE \d+):.*/m, '')
      # Rails' IP spoofing error quotes the headers it compared.
      .gsub(/(HTTP_\w+)="(?:[^"\\]|\\.)*"/, '\1=[ip]')
      .gsub(/[\w.+-]+@[\w-]+(?:\.[\w-]+)+/, '[email]')
  end

  config.before_breadcrumb = lambda do |breadcrumb, _hint|
    scrub_data.call(breadcrumb.data) if breadcrumb.data.is_a?(Hash)
    breadcrumb
  end

  config.before_send = lambda do |event, _hint|
    event.exception&.values&.each { |exception| exception.value = scrub_message.call(exception.value) }
    scrub_headers.call(event)
  end

  config.before_send_transaction = lambda do |event, _hint|
    event.spans.each do |span|
      scrub_data.call(span[:data])

      case span[:op]
      when 'db.sql.active_record'
        # Keep the shape of the query, without its string literals.
        span[:description] = span[:description].to_s.scrub.gsub(/'(?:[^']|'')*'/, "'?'")
      when 'db.redis'
        # Keep the command only: Rack::Attack's keys hold the email and the IP.
        span[:description] = span[:description].to_s.split.first
      end
    end

    scrub_headers.call(event)
  end
end
