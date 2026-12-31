require 'rails_helper'
require 'open3'

RSpec.describe '.claude/hooks/guard-bash.sh' do
  before { skip 'jq is required by the hooks' unless system('which jq > /dev/null') }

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
      'RAILS_ENV=testing bin/rails db:drop',
      'bin/rails db:setup',
      'bin/rails db:truncate_all',
      'bin/rails db:seed:replant',
      'RAILS_ENV=test RAILS_ENV=development bin/rails db:drop',
      'RAILS_ENV=test env RAILS_ENV=development bin/rails db:drop',
      "bin/rails \\\n  db:drop"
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
      'git restore --staged --worktree app/models/user.rb',
      'git restore --staged -W app/models/user.rb',
      'git restore --staged a && git restore b',
      'git restore b # --staged',
      'git checkout ./',
      'git checkout "."',
      'git checkout .;',
      '(git checkout .)',
      'git checkout -f',
      'git checkout --force develop',
      'git switch -f develop',
      'git switch --discard-changes develop',
      'git stash drop',
      'git stash clear',
      'git checkout -qf',
      'git switch -fq develop',
      'git checkout -fb x',
      'git switch -fc x',
      'git checkout ./app/models/user.rb',
      'git checkout "./app/models/user.rb"',
      'git checkout HEAD app/models/user.rb',
      'git checkout -q develop app/models/user.rb',
      'git checkout ..',
      'git checkout ../lib',
      'git checkout :/',
      "git checkout '*.rb'"
    ],
    # A comment ends at the newline, whatever its last character is.
    'commands after a comment that ends in a backslash' => [
      "# tidy up \\\ngit push",
      "ls # tidy up \\\ngit push",
      "# tidy up \\\ngit restore app/models/user.rb",
      "echo \"\n# x\"; git push"
    ],
    # The shell removes a trailing backslash and its newline, even inside a word.
    'commands continued on the next line' => [
      "git \\\n  commit -m x",
      "git \\\n  push",
      "git pu\\\nsh",
      "git reset \\\n  --hard",
      "git checkout \\\n  .",
      "git checkout \\\n  -- app/models/user.rb",
      "git stash \\\n  drop",
      "echo SECRET=1 > \\\n  .env"
    ]
  }

  allowed = {
    'the test database' => [
      'RAILS_ENV=test bin/rails db:drop',
      'RAILS_ENV=test bin/rails db:schema:load',
      'cd app && RAILS_ENV=test bin/rails db:reset',
      'DISABLE_DATABASE_ENVIRONMENT_CHECK=1 RAILS_ENV="test" bin/rails db:drop',
      'env RAILS_ENV=test bin/rails db:drop',
      "RAILS_ENV=test \\\n  bin/rails db:drop"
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
      'git checkout develop && ls .',
      'git checkout develop 2>/dev/null',
      'git checkout develop # back to the base',
      'git checkout -b feat/x develop',
      'git checkout -bfix',
      'git checkout --track origin/feat/x',
      'git checkout HEAD~1',
      'git switch develop',
      'git stash',
      'git stash pop'
    ],
    # Not caught: telling `git checkout <file>` from `git checkout <branch>` needs
    # the ref list. Listed so that closing the gap is a deliberate change.
    'a bare checkout path, a known limit' => [
      'git checkout app/models/user.rb'
    ]
  }

  # RAILS_ENV=test has to be an assignment in front of the command itself. Behind
  # a wrapper the hook cannot tell that it applies, so it refuses.
  [
    'export RAILS_ENV=test && bin/rails db:drop',
    'time RAILS_ENV=test bin/rails db:drop'
  ].each do |command|
    it("denies the wrapped form #{command}") { expect(decision_for(command)).to eq('deny') }
  end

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

  # The hook has a 10 second timeout, so it has to decide well within that.
  it 'denies the last line of a very long command in time', :aggregate_failures do
    command = "cat <<'TXT' > notes.txt\n#{"some text\n" * 3000}TXT\ngit restore app/models/user.rb"
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    expect(decision_for(command)).to eq('deny')
    expect(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).to be < 5
  end

  it 'allows a payload with no command' do
    expect(decision_for(nil)).to eq('allow')
  end
end
