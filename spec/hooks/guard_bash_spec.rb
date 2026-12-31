require 'rails_helper'
require 'open3'

RSpec.describe '.claude/hooks/guard-bash.sh' do
  def decision_for(command)
    payload = { tool_input: { command: } }.to_json
    output, status = Open3.capture2(Rails.root.join('.claude/hooks/guard-bash.sh').to_s, stdin_data: payload)
    raise "hook exited with #{status.exitstatus}" unless status.success?

    output.empty? ? 'allow' : JSON.parse(output).dig('hookSpecificOutput', 'permissionDecision')
  end

  denied = {
    'production' => [
      'RAILS_ENV=production bin/rails runner "User.count"',
      'RAILS_ENV="production" bin/rails console',
      'DATABASE_URL=postgres://db/app_production bin/rails runner "User.count"'
    ],
    'destructive database tasks' => [
      'bin/rails db:drop',
      'RAILS_ENV=development bin/rails db:reset',
      'bundle exec rake db:migrate:reset',
      'bin/rails db:schema:load',
      'echo RAILS_ENV=test; bin/rails db:drop',
      'RAILS_ENV=test bin/rails db:prepare && bin/rails db:drop',
      'bin/rails db:drop # RAILS_ENV=test',
      'bin/rails db:drop "RAILS_ENV=test"',
      'bin/rails db:drop RAILS_ENV=test',
      'RAILS_ENV=testing bin/rails db:drop'
    ],
    'writes to secrets' => [
      'echo SECRET=1 > .env',
      'echo SECRET=1 >> .env.production',
      'cp .env /tmp/copy',
      'rm config/master.key',
      'tee config/credentials/production.yml.enc',
      'sed -i s/a/b/ .env'
    ],
    'commits and pushes' => [
      'git commit -m "x"',
      'git add . && git commit -m "x"',
      'git -C dir commit',
      'git push origin develop',
      'git -c user.name=x push'
    ],
    'commands that discard uncommitted work' => [
      'git reset --hard HEAD~1',
      'git clean -fd',
      'git clean --force',
      'git checkout .',
      'git checkout -- app/models/user.rb',
      'git checkout develop -- app/models/user.rb',
      'git checkout HEAD .',
      'git restore app/models/user.rb',
      'git restore --staged --worktree app/models/user.rb'
    ]
  }

  allowed = {
    'the test database' => [
      'RAILS_ENV=test bin/rails db:drop',
      'RAILS_ENV=test bin/rails db:schema:load',
      'cd app && RAILS_ENV=test bin/rails db:reset',
      'DISABLE_DATABASE_ENVIRONMENT_CHECK=1 RAILS_ENV="test" bin/rails db:drop',
      'env RAILS_ENV=test bin/rails db:drop'
    ],
    'non-destructive database tasks' => [
      'bin/rails db:migrate:status'
    ],
    'sample files' => [
      'echo SECRET= >> .env.sample',
      'cp .env.sample /tmp/copy'
    ],
    'read-only git and staging' => [
      'git status',
      'git log --grep=commit',
      'git add app/models/user.rb',
      'git restore --staged app/models/user.rb'
    ],
    'switching branches' => [
      'git checkout develop',
      'git checkout -b feat/x',
      'git checkout develop && ls .'
    ]
  }

  denied.each do |group, commands|
    describe "denies #{group}" do
      commands.each do |command|
        it(command) { expect(decision_for(command)).to eq('deny') }
      end
    end
  end

  allowed.each do |group, commands|
    describe "allows #{group}" do
      commands.each do |command|
        it(command) { expect(decision_for(command)).to eq('allow') }
      end
    end
  end

  it 'allows a payload with no command' do
    expect(decision_for(nil)).to eq('allow')
  end
end
