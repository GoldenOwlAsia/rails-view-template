require 'rails_helper'
require 'open3'

RSpec.describe '.claude/hooks/protect-files.sh' do
  before { skip 'jq is required by the hooks' unless system('which jq > /dev/null') }

  def decision_for(file_path)
    payload = { tool_input: { file_path: } }.to_json
    output, status = Open3.capture2(Rails.root.join('.claude/hooks/protect-files.sh').to_s, stdin_data: payload)
    raise "hook exited with #{status.exitstatus}" unless status.success?

    output.empty? ? 'allow' : JSON.parse(output).dig('hookSpecificOutput', 'permissionDecision')
  end

  # Edit and Write always send absolute paths.
  %w[
    /app/.env
    /app/.env.production
    /app/config/master.key
    /app/config/credentials/production.key
    /app/config/credentials/production.yml.enc
    /app/certs/server.pem
  ].each do |path|
    it("denies #{path}") { expect(decision_for(path)).to eq('deny') }
  end

  %w[
    /app/.env.sample
    /app/.env.example
    /app/config/master.key.sample
    /app/app/models/user.rb
    /app/config/environments/production.rb
  ].each do |path|
    it("allows #{path}") { expect(decision_for(path)).to eq('allow') }
  end

  it 'allows a payload with no file path' do
    expect(decision_for(nil)).to eq('allow')
  end
end
