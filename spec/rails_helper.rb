require 'simplecov'

SimpleCov.start do
  skip 'config/'
  skip 'spec/'
  group 'Components', 'app/components'
  group 'Models', 'app/models'
  group 'Controllers', 'app/controllers'
  group 'Jobs', 'app/jobs'
  group 'Mailers', 'app/mailers'
  group 'Operations', 'app/operations'
  group 'Policies', 'app/policies'
  group 'Presenters', 'app/presenters'
  group 'Queries', 'app/queries'
  group 'Validators', 'app/validators'
end

require 'spec_helper'
ENV['RAILS_ENV'] ||= 'test'
require_relative '../config/environment'

abort('The Rails environment is running in production mode!') if Rails.env.production?
require 'rspec/rails'
require 'faker'

Rails.root.glob('spec/supports/**/*.rb').each { |f| require f }

begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

RSpec.configure do |config|
  config.fixture_paths = [
    Rails.root.join('spec/fixtures')
  ]
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!
end
