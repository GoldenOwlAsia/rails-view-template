require 'rails_helper'

RSpec.describe 'AI configuration' do
  def frontmatter(path)
    yaml = path.read[/\A---\n(.*?)\n---\n/m, 1]
    yaml ? YAML.safe_load(yaml) : {}
  end

  def relative(path)
    path.relative_path_from(Rails.root).to_s
  end

  describe 'skills' do
    let(:skills) { Rails.root.glob('.claude/skills/*/SKILL.md') }

    it 'names every skill after its directory' do
      strays = skills.reject { |path| frontmatter(path)['name'] == path.dirname.basename.to_s }

      message = "#{strays.map { |path| relative(path) }.join(', ')}: `name` in the frontmatter does not match " \
                'the directory, so the skill is invoked under one name and found under another.'

      expect(strays).to be_empty, message
    end

    it 'has every description say what the skill is not for' do
      strays = skills.reject { |path| frontmatter(path)['description'].to_s.match?(/\bnot for\b/i) }

      message = "#{strays.map { |path| relative(path) }.join(', ')}: the description has no \"Not for ...\" clause. " \
                'Skills are picked by description, so each one states what it leaves to its neighbours — ' \
                'see AGENTS.md, "Architecture".'

      expect(strays).to be_empty, message
    end
  end

  describe 'rules' do
    # A rule with no `paths:` is loaded in every session, which is deliberate for
    # rails-architecture.md. A pattern that matches nothing is never deliberate.
    it 'has every path pattern match at least one file' do
      dead = Rails.root.glob('.claude/rules/*.md').flat_map do |path|
        Array(frontmatter(path)['paths'])
          .reject { |pattern| Rails.root.glob(pattern).any? }
          .map { |pattern| "#{relative(path)}: #{pattern}" }
      end

      message = "Pattern matching no file:\n#{dead.join("\n")}\n" \
                'The rule never loads for it. Fix the pattern, or drop it if the directory is gone.'

      expect(dead).to be_empty, message
    end
  end
end
