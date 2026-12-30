require 'rails_helper'
require 'sentry/test_helper'

RSpec.describe Sentry do
  include Sentry::TestHelper

  before do
    setup_sentry_test
    allow(DashboardPresenter).to receive(:new).and_raise('boom')
  end

  after { teardown_sentry_test }

  it 'identifies the signed-in user by id only', :aggregate_failures do
    admin = create(:user, :admin)
    sign_in admin

    expect { get admin_root_path }.to raise_error('boom')

    expect(last_sentry_event.user).to eq(id: admin.id)
    expect(last_sentry_event.to_h.to_json).not_to include(admin.email)
  end
end
