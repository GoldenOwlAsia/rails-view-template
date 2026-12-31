Sentry.init do |config|
  config.dsn = ENV['SENTRY_DSN']
  config.traces_sample_rate = ENV.fetch('SENTRY_TRACES_SAMPLE_RATE', '0.1').to_f
  config.profiles_sample_rate = ENV.fetch('SENTRY_PROFILES_SAMPLE_RATE', '0.1').to_f
  config.enabled_environments = ['staging', 'production']
  config.send_default_pii = false
  config.breadcrumbs_logger = [:active_support_logger, :http_logger]

  without_query = ->(url) { url.to_s.partition('?').first }

  scrub_data = lambda do |data|
    data.except!(:params, :sql, :key, 'cache.key')
    [:path, :location, :url].each { |key| data[key] = without_query.call(data[key]) if data[key] }
  end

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
      .sub(/\n(?:DETAIL|CONTEXT|LINE \d+):.*/m, '')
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
        span[:description] = span[:description].to_s.scrub.gsub(/'(?:[^']|'')*'/, "'?'")
      when 'db.redis'
        span[:description] = span[:description].to_s.split.first
      end
    end

    scrub_headers.call(event)
  end
end
