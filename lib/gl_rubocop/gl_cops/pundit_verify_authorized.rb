# frozen_string_literal: true

module GLRubocop
  module GLCops
    # Enforces that root controllers inheriting directly from ActionController::Base
    # or Administrate::ApplicationController include PunditEnforcement or declare an
    # unscoped after_action :verify_authorized callback.
    #
    # Good:
    #   class ApplicationController < ActionController::Base
    #     include PunditEnforcement
    #   end
    #
    #   class Nonprofits::ApplicationController < ::Administrate::ApplicationController
    #     after_action :verify_authorized, except: :index
    #   end
    #
    # Bad:
    #   class ApplicationController < ActionController::Base
    #   end
    #
    #   class CustomController < ::Administrate::ApplicationController
    #     include Pundit::Authorization
    #   end
    #
    #   class PartialController < ActionController::Base
    #     after_action :verify_authorized, only: :show
    #   end
    class PunditVerifyAuthorized < RuboCop::Cop::Base
      MSG = 'Base controllers inheriting from ActionController::Base or ' \
            'Administrate::ApplicationController must include PunditEnforcement ' \
            'or declare after_action :verify_authorized.'

      ROOT_BASE_CLASSES = %w[
        ActionController::Base
        Administrate::ApplicationController
      ].freeze

      def on_class(node)
        return unless root_base_controller?(node.parent_class)
        return if enforces_pundit_authorization?(node.body)

        range = node.loc.keyword.join(node.parent_class.source_range)
        add_offense(range)
      end

      private

      def root_base_controller?(parent_class)
        ROOT_BASE_CLASSES.include?(normalized_const_name(parent_class))
      end

      def normalized_const_name(const_node)
        return nil unless const_node&.const_type?

        namespace, name = *const_node
        return name.to_s if namespace.nil? || namespace.cbase_type?

        prefix = normalized_const_name(namespace)
        prefix ? "#{prefix}::#{name}" : nil
      end

      def enforces_pundit_authorization?(body)
        statements_for(body).any? do |statement|
          includes_pundit_enforcement?(statement) || declares_verify_authorized?(statement)
        end
      end

      def statements_for(body)
        return [] unless body

        body.begin_type? ? body.children : [body]
      end

      def includes_pundit_enforcement?(node)
        return false unless implicit_or_self_send?(node, :include)

        node.arguments.any? do |arg|
          const_name = normalized_const_name(arg)
          const_name == 'PunditEnforcement' || const_name&.end_with?('::PunditEnforcement')
        end
      end

      def declares_verify_authorized?(node)
        return false unless implicit_or_self_send?(node, :after_action)
        return false unless node.arguments.any? { |arg| callback_named?(arg, :verify_authorized) }

        !scoped_with_only?(node.arguments)
      end

      def implicit_or_self_send?(node, method_name)
        node.send_type? && (node.receiver.nil? || node.receiver.self_type?) &&
          node.method_name == method_name
      end

      def callback_named?(node, name)
        (node.sym_type? && node.value == name) || (node.str_type? && node.value == name.to_s)
      end

      def scoped_with_only?(arguments)
        arguments.any? do |arg|
          arg.hash_type? && arg.pairs.any? { |pair| callback_named?(pair.key, :only) }
        end
      end
    end
  end
end
