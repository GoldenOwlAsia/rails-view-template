require 'rails_helper'
require 'sentry/test_helper'

RSpec.describe Sentry do
  include Sentry::TestHelper

  # The railtie subscribes to SQL, cache and view events only when tracing is on at
  # boot, which it is not in test. Without this those spans are never recorded.
  # Not undone afterwards: Sentry unsubscribes by event name, which also removes
  # Rails' own subscribers. Left in place, these do nothing outside a transaction.
  before do
    setup_sentry_test { |config| config.traces_sample_rate = 1.0 }
    Sentry::Rails::Tracing.register_subscribers(described_class.configuration.rails.tracing_subscribers)
    Sentry::Rails::Tracing.subscribe_tracing_events
    Sentry::Rails::Tracing.patch_active_support_notifications
    allow(DashboardPresenter).to receive(:new).and_raise('boom')
  end

  after { teardown_sentry_test }

  def error_event
    sentry_events.grep(Sentry::ErrorEvent).last
  end

  def transaction_event
    sentry_events.grep(Sentry::TransactionEvent).last
  end

  # Everything sent except stack traces: those quote this file, search terms included.
  def sent_payload
    sentry_events.map { |event| event.to_h.except(:exception) }.to_json
  end

  it 'identifies the signed-in user by id only', :aggregate_failures do
    admin = create(:user, :admin)
    sign_in admin

    expect { get admin_root_path }.to raise_error('boom')

    expect(error_event.user).to eq(id: admin.id)
    expect(error_event.to_h.to_json).not_to include(admin.email)
  end

  it 'keeps request params and query strings out of breadcrumbs and spans', :aggregate_failures do
    sign_in create(:user, :admin)

    expect { get admin_root_path(first_name: 'Zelda') }.to raise_error('boom')

    expect(error_event.breadcrumbs.map(&:category)).to include('process_action.action_controller')
    expect(transaction_event.spans.pluck(:op)).to include('view.process_action.action_controller')
    expect(sent_payload).not_to include('Zelda')
  end

  it 'keeps a password reset token in the Referer header out of every event', :aggregate_failures do
    token = create(:user).send_reset_password_instructions
    allow(User).to receive(:reset_password_by_token).and_raise('boom')

    expect do
      patch user_password_path,
        params: { user: { reset_password_token: token, password: 'x', password_confirmation: 'x' } },
        headers: { 'Referer' => edit_user_password_url(reset_password_token: token) }
    end.to raise_error('boom')

    expect(error_event.request.headers['Referer']).to eq(edit_user_password_url)
    expect(transaction_event.request.headers['Referer']).to eq(edit_user_password_url)
    expect(sent_payload).not_to include(token)
  end

  it 'keeps admin search terms out of breadcrumbs and spans', :aggregate_failures do
    create(:user, first_name: 'Qsearchterm')
    sign_in create(:user, :admin)
    allow_any_instance_of(Admin::UserPolicy).to receive(:edit?).and_raise('boom') # rubocop:disable RSpec/AnyInstance

    expect { get admin_users_path(q: { first_name_or_last_name_or_email_cont: 'Qsearchterm' }) }
      .to raise_error(/boom/)

    expect(error_event.breadcrumbs.map(&:category)).to include('sql.active_record')
    expect(transaction_event.spans.pluck(:description)).to include(/ILIKE '\?'/)
    expect(sent_payload).not_to include('Qsearchterm')
  end

  # Rack::Attack puts both in its cache keys. When Redis is down it falls back from
  # increment to write, which is recorded differently, so force that path.
  it 'keeps the login email and the client IP out of cache keys', :aggregate_failures do
    allow(Rack::Attack.cache).to receive(:store)
      .and_return(ActiveSupport::Cache::RedisCacheStore.new(url: 'redis://127.0.0.1:1/0'))

    post user_session_path,
      params: { user: { email: 'probe.person@example.com', password: 'wrong' } },
      env: { 'REMOTE_ADDR' => '203.0.113.7' }

    expect(transaction_event.spans.pluck(:op)).to include('cache.put')
    expect(transaction_event.breadcrumbs.map(&:category)).to include('cache_write.active_support')
    expect(sent_payload).not_to match(/probe\.person|203\.0\.113\.7/)
  end

  it 'keeps only the command name of a Redis call' do
    transaction = described_class.start_transaction(name: 'test', op: 'test')
    described_class.get_current_scope.set_span(transaction)
    Sentry::Redis.new([['INCRBY', 'logins/email:probe.person@example.com', 1]], 'localhost', 6379, 0).instrument { nil }
    transaction.finish

    expect(transaction_event.spans.pluck(:op, :description)).to eq([['db.redis', 'INCRBY']])
  end

  it 'keeps the client IP in proxy headers out of every event', :aggregate_failures do
    sign_in create(:user, :admin)
    headers = ['Forwarded', 'CF-Connecting-IP', 'True-Client-IP', 'X-Envoy-External-Address']
      .index_with('203.0.113.7').merge('X-Forwarded-Proto' => 'https')

    expect { get admin_root_path, headers: }.to raise_error('boom')

    expect(error_event.request.headers).to include('X-Forwarded-Proto' => 'https')
    expect(transaction_event.request.headers).to include('X-Forwarded-Proto' => 'https')
    expect(sent_payload).not_to include('203.0.113.7')
  end

  describe 'exception messages' do
    def sent_messages(error)
      described_class.capture_exception(error)
      error_event.exception.values.map(&:value)
    end

    def duplicate_email_error(email)
      build(:user, email:).save!(validate: false)
    rescue ActiveRecord::RecordNotUnique => e
      e
    end

    it 'drops the row values PostgreSQL reports, from the cause too', :aggregate_failures do
      user = create(:user)

      messages = sent_messages(duplicate_email_error(user.email))

      expect(messages.size).to eq(2)
      expect(messages).to all(include('duplicate key value violates unique constraint'))
      expect(messages.join).not_to include(user.email)
    end

    it 'masks an email address' do
      expect(sent_messages(RuntimeError.new('No account for probe.person@example.com')))
        .to contain_exactly(start_with('No account for [email]'))
    end

    it 'masks the client IP of a spoofing error', :aggregate_failures do
      message = 'IP spoofing attack?! HTTP_CLIENT_IP="203.0.113.7" HTTP_X_FORWARDED_FOR="203.0.113.8"'

      expect(sent_messages(ActionDispatch::RemoteIp::IpSpoofAttackError.new(message)).join)
        .to include('HTTP_CLIENT_IP=[ip] HTTP_X_FORWARDED_FOR=[ip]')
    end
  end

  describe 'before_breadcrumb' do
    def scrubbed(data)
      crumb = Sentry::Breadcrumb.new(data:)
      described_class.configuration.before_breadcrumb.call(crumb, {}).data
    end

    it 'drops the query string of a redirect' do
      expect(scrubbed(location: 'http://example.com/users?q=Zelda')).to eq(location: 'http://example.com/users')
    end

    it 'accepts the Pathname that send_file reports' do
      path = Rails.public_path.join('icon.png')

      expect(scrubbed(path:)).to eq(path: path.to_s)
    end
  end
end
