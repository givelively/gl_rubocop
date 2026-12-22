# frozen_string_literal: true

require 'yaml'
require 'rubocop'
require 'rubocop/rspec/support'
require 'gl_rubocop/gl_cops/pundit_verify_authorized'

RSpec.describe GLRubocop::GLCops::PunditVerifyAuthorized do
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new(config) }

  let(:defaults) { YAML.safe_load_file(File.expand_path('../../../default.yml', __dir__)) }
  let(:config) do
    RuboCop::Config.new(
      'AllCops' => { 'DisplayCopNames' => true },
      'GLCops/PunditVerifyAuthorized' => defaults['GLCops/PunditVerifyAuthorized'].merge(
        'Enabled' => true
      )
    )
  end

  it 'is disabled by default in default.yml' do
    expect(defaults.dig('GLCops/PunditVerifyAuthorized', 'Enabled')).to be(false)
  end

  it 'flags a controller inheriting from ActionController::Base without Pundit enforcement' do
    expect_offense(<<~RUBY)
      class ApplicationController < ActionController::Base
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditVerifyAuthorized: Base controllers inheriting from ActionController::Base or Administrate::ApplicationController must include PunditEnforcement or declare after_action :verify_authorized.
        include Pundit::Authorization
      end
    RUBY
  end

  it 'flags a controller inheriting from ::ActionController::Base without Pundit enforcement' do
    expect_offense(<<~RUBY)
      module Donors
        class ApplicationController < ::ActionController::Base
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditVerifyAuthorized: Base controllers inheriting from ActionController::Base or Administrate::ApplicationController must include PunditEnforcement or declare after_action :verify_authorized.
        end
      end
    RUBY
  end

  it 'flags a controller inheriting from Administrate::ApplicationController without enforcement' do
    expect_offense(<<~RUBY)
      module Nonprofits
        class ApplicationController < ::Administrate::ApplicationController
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditVerifyAuthorized: Base controllers inheriting from ActionController::Base or Administrate::ApplicationController must include PunditEnforcement or declare after_action :verify_authorized.
        end
      end
    RUBY
  end

  it 'flags a root controller declaring only a scoped after_action :verify_authorized' do
    expect_offense(<<~RUBY)
      class ApplicationController < ActionController::Base
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditVerifyAuthorized: Base controllers inheriting from ActionController::Base or Administrate::ApplicationController must include PunditEnforcement or declare after_action :verify_authorized.
        after_action :verify_authorized, only: :show
      end
    RUBY
  end

  it 'flags a root controller declaring only after_action :verify_policy_scoped' do
    expect_offense(<<~RUBY)
      class ApplicationController < ActionController::Base
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditVerifyAuthorized: Base controllers inheriting from ActionController::Base or Administrate::ApplicationController must include PunditEnforcement or declare after_action :verify_authorized.
        after_action :verify_policy_scoped
      end
    RUBY
  end

  it 'flags a root controller with after_action :verify_authorized nested in a method' do
    expect_offense(<<~RUBY)
      class ApplicationController < ActionController::Base
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditVerifyAuthorized: Base controllers inheriting from ActionController::Base or Administrate::ApplicationController must include PunditEnforcement or declare after_action :verify_authorized.
        def setup
          after_action :verify_authorized
        end
      end
    RUBY
  end

  it 'flags a root controller with conditional include PunditEnforcement' do
    expect_offense(<<~RUBY)
      class ApplicationController < ActionController::Base
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditVerifyAuthorized: Base controllers inheriting from ActionController::Base or Administrate::ApplicationController must include PunditEnforcement or declare after_action :verify_authorized.
        if true
          include PunditEnforcement
        end
      end
    RUBY
  end

  it 'allows a root controller that includes PunditEnforcement' do
    expect_no_offenses(<<~RUBY)
      class ApplicationController < ActionController::Base
        include PunditEnforcement
      end
    RUBY
  end

  it 'allows a root controller that includes a namespaced PunditEnforcement' do
    expect_no_offenses(<<~RUBY)
      module Nonprofits
        class ApplicationController < ::Administrate::ApplicationController
          include OtherConcern, Concerns::PunditEnforcement
        end
      end
    RUBY
  end

  it 'allows a root controller declaring after_action :verify_authorized' do
    expect_no_offenses(<<~RUBY)
      class ApplicationController < ActionController::Base
        after_action :verify_authorized
      end
    RUBY
  end

  it 'allows a root controller declaring after_action :verify_authorized with except: or unless:' do
    expect_no_offenses(<<~RUBY)
      module Nonprofits
        class ApplicationController < ::Administrate::ApplicationController
          after_action :verify_authorized, except: :index
        end
      end

      class OtherController < ActionController::Base
        after_action :verify_authorized, unless: :devise_controller?
      end
    RUBY
  end

  it 'allows explicit self receivers for include PunditEnforcement and after_action' do
    expect_no_offenses(<<~RUBY)
      class ApplicationController < ActionController::Base
        self.include PunditEnforcement
      end

      class OtherController < ::Administrate::ApplicationController
        self.after_action :verify_authorized
      end
    RUBY
  end

  it 'flags include PunditEnforcement and after_action on unrelated receivers' do
    expect_offense(<<~RUBY)
      class ApplicationController < ActionController::Base
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditVerifyAuthorized: Base controllers inheriting from ActionController::Base or Administrate::ApplicationController must include PunditEnforcement or declare after_action :verify_authorized.
        other.include PunditEnforcement
      end

      class OtherController < ActionController::Base
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ GLCops/PunditVerifyAuthorized: Base controllers inheriting from ActionController::Base or Administrate::ApplicationController must include PunditEnforcement or declare after_action :verify_authorized.
        other.after_action :verify_authorized
      end
    RUBY
  end

  it 'allows string callback names and multiple callbacks on after_action' do
    expect_no_offenses(<<~RUBY)
      class ApplicationController < ActionController::Base
        after_action :track_request, 'verify_authorized'
      end
    RUBY
  end

  it 'does not flag controllers inheriting from ApplicationController or other namespaces' do
    expect_no_offenses(<<~RUBY)
      class OrdersController < ApplicationController
      end

      class CustomController < MyApp::ActionController::Base
      end

      class HealthController < ActionController::API
      end
    RUBY
  end
end
