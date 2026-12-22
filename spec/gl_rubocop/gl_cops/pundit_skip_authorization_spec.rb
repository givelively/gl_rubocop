# frozen_string_literal: true

require 'yaml'
require 'rubocop'
require 'rubocop/rspec/support'
require 'gl_rubocop/gl_cops/pundit_skip_authorization'

RSpec.describe GLRubocop::GLCops::PunditSkipAuthorization do
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new(config) }

  let(:defaults) { YAML.safe_load_file(File.expand_path('../../../default.yml', __dir__)) }
  let(:config) do
    RuboCop::Config.new(
      'AllCops' => { 'DisplayCopNames' => true },
      'GLCops/PunditSkipAuthorization' => defaults['GLCops/PunditSkipAuthorization'].merge(
        'Enabled' => true
      )
    )
  end

  def investigate_with_redundant_disable(source)
    full_config = RuboCop::Config.new(
      'AllCops' => { 'DisplayCopNames' => true },
      'GLCops/PunditSkipAuthorization' => defaults['GLCops/PunditSkipAuthorization'].merge(
        'Enabled' => true
      ),
      'Lint/RedundantCopDisableDirective' => { 'Enabled' => true }
    )
    processed_source = RuboCop::ProcessedSource.new(source, 3.4, 'app/controllers/foo.rb')
    processed_source.config = full_config
    processed_source.registry = RuboCop::Cop::Registry.new(
      [described_class, RuboCop::Cop::Lint::RedundantCopDisableDirective]
    )
    team = RuboCop::Cop::Team.mobilize(processed_source.registry, full_config)
    team.investigate(processed_source).offenses.reject(&:disabled?)
  end

  it 'is disabled by default in default.yml' do
    expect(defaults.dig('GLCops/PunditSkipAuthorization', 'Enabled')).to be(false)
  end

  context 'with unscoped skip_after_action' do
    it 'flags skip_after_action :verify_authorized without only:' do
      expect_offense(<<~RUBY)
        class ReportsController < ApplicationController
          skip_after_action :verify_authorized
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditSkipAuthorization: Do not use unscoped `skip_after_action :verify_authorized`. Use `skip_authorization` inside the specific action (or an explicit `only:` list for inherited/engine actions) with `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.
        end
      RUBY
    end

    it 'flags skip_after_action :verify_policy_scoped without only:' do
      expect_offense(<<~RUBY)
        class ReportsController < ApplicationController
          skip_after_action :verify_policy_scoped
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditSkipAuthorization: Do not use unscoped `skip_after_action :verify_policy_scoped`. Use `skip_policy_scope` inside the specific action, or pass an explicit `only:` list for inherited/engine actions with `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.
        end
      RUBY
    end

    it 'flags skip_after_action with except:, empty only:, or nil only:' do
      expect_offense(<<~RUBY)
        class ReportsController < ApplicationController
          skip_after_action :verify_authorized, except: :index
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditSkipAuthorization: Do not use unscoped `skip_after_action :verify_authorized`. Use `skip_authorization` inside the specific action (or an explicit `only:` list for inherited/engine actions) with `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.
          skip_after_action :verify_authorized, only: []
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditSkipAuthorization: Do not use unscoped `skip_after_action :verify_authorized`. Use `skip_authorization` inside the specific action (or an explicit `only:` list for inherited/engine actions) with `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.
          skip_after_action :verify_policy_scoped, only: nil
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditSkipAuthorization: Do not use unscoped `skip_after_action :verify_policy_scoped`. Use `skip_policy_scope` inside the specific action, or pass an explicit `only:` list for inherited/engine actions with `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.
        end
      RUBY
    end

    it 'flags multiple protected callbacks and string callback names' do
      expect_offense(<<~RUBY)
        class ReportsController < ApplicationController
          skip_after_action :verify_authorized, 'verify_policy_scoped'
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditSkipAuthorization: Do not use unscoped `skip_after_action :verify_authorized, :verify_policy_scoped`. Use `skip_authorization` (with `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`) and `skip_policy_scope` inside the specific action, or pass an explicit `only:` list for inherited/engine actions with `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.
        end
      RUBY
    end

    it 'flags skip_after_action with dynamic only: variable' do
      expect_offense(<<~RUBY)
        class ReportsController < ApplicationController
          skip_after_action :verify_authorized, only: ACTIONS
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditSkipAuthorization: Do not use unscoped `skip_after_action :verify_authorized`. Use `skip_authorization` inside the specific action (or an explicit `only:` list for inherited/engine actions) with `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.
        end
      RUBY
    end

    it 'deduplicates repeated protected callbacks in the message' do
      expect_offense(<<~RUBY)
        class ReportsController < ApplicationController
          skip_after_action :verify_authorized, 'verify_authorized'
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditSkipAuthorization: Do not use unscoped `skip_after_action :verify_authorized`. Use `skip_authorization` inside the specific action (or an explicit `only:` list for inherited/engine actions) with `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.
        end
      RUBY
    end
  end

  context 'with scoped skip_after_action' do
    it 'flags scoped skip_after_action without an inline disable directive' do
      expect_offense(<<~RUBY)
        class CartsController < ApplicationController
          skip_after_action :verify_authorized, only: :create
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditSkipAuthorization: Authorization opt-out requires an inline justification directive: `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.
          skip_after_action :verify_policy_scoped, only: %i[index show]
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditSkipAuthorization: Authorization opt-out requires an inline justification directive: `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.
        end
      RUBY
    end

    it 'allows scoped skip_after_action with an inline disable directive and reason' do
      source = <<~RUBY
        class PortalsController < ApplicationController
          skip_after_action :verify_authorized, only: %i[show] # rubocop:disable GLCops/PunditSkipAuthorization -- Inherited engine action
        end
      RUBY

      expect(investigate_with_redundant_disable(source)).to be_empty
    end
  end

  context 'with skip_authorization' do
    it 'flags skip_authorization without an inline disable directive' do
      expect_offense(<<~RUBY)
        class PublicController < ApplicationController
          def show
            skip_authorization
            ^^^^^^^^^^^^^^^^^^ GLCops/PunditSkipAuthorization: Authorization opt-out requires an inline justification directive: `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.
          end
        end
      RUBY
    end

    it 'flags skip_authorization with a plain comment instead of rubocop:disable' do
      expect_offense(<<~RUBY)
        class PublicController < ApplicationController
          def show
            skip_authorization # Public endpoint
            ^^^^^^^^^^^^^^^^^^ GLCops/PunditSkipAuthorization: Authorization opt-out requires an inline justification directive: `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.
          end
        end
      RUBY
    end

    it 'flags self.skip_authorization' do
      expect_offense(<<~RUBY)
        class PublicController < ApplicationController
          def show
            self.skip_authorization
            ^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditSkipAuthorization: Authorization opt-out requires an inline justification directive: `# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.
          end
        end
      RUBY
    end

    it 'allows skip_authorization with inline rubocop:disable and no redundant disable' do
      source = <<~RUBY
        class PublicController < ApplicationController
          def show
            skip_authorization # rubocop:disable GLCops/PunditSkipAuthorization -- Public endpoint
          end
        end
      RUBY

      expect(investigate_with_redundant_disable(source)).to be_empty
    end
  end

  it 'does not flag unrelated callbacks, receivers, or block-form Doorkeeper DSL' do
    expect_no_offenses(<<~RUBY)
      class SomeController < ApplicationController
        skip_after_action :track_metrics
        skip_before_action :verify_authorized
      end

      other.skip_authorization
      skip_authorization { true }
    RUBY
  end
end
