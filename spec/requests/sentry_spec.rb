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

  it 'keeps request params and query strings out of breadcrumbs', :aggregate_failures do
    sign_in create(:user, :admin)

    expect { get admin_root_path(first_name: 'Zelda') }.to raise_error('boom')

    expect(last_sentry_event.breadcrumbs.map(&:category)).to include('process_action.action_controller')
    expect(last_sentry_event.breadcrumbs.to_h.to_json).not_to include('Zelda')
  end
end
