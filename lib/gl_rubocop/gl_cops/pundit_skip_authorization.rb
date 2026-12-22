# frozen_string_literal: true

module GLRubocop
  module GLCops
    # Forbids unscoped class-level skip_after_action :verify_authorized or
    # :verify_policy_scoped and requires an inline justification directive on
    # skip_authorization and scoped skip_after_action calls.
    #
    # RuboCop's CommentConfig suppresses any offense from this cop on a line
    # carrying a disable directive for `GLCops/PunditSkipAuthorization`, so
    # verifying that `-- <reason>` is non-empty and that unscoped
    # skip_after_action calls are never suppressed relies on code review.
    #
    # Good:
    #   def show
    #     skip_authorization # [disable directive] GLCops/PunditSkipAuthorization -- Public endpoint
    #   end
    #
    #   skip_after_action :verify_authorized, only: %i[show] # [disable directive] GLCops/PunditSkipAuthorization -- Inherited action
    #
    # Bad:
    #   skip_after_action :verify_authorized
    #   skip_after_action :verify_policy_scoped
    #   skip_after_action :verify_authorized, except: :index
    #   skip_after_action :verify_authorized, only: []
    #   skip_after_action :verify_authorized, only: :show
    #
    #   def show
    #     skip_authorization
    #   end
    class PunditSkipAuthorization < RuboCop::Cop::Base
      MSG_UNSCOPED = 'Do not use unscoped `skip_after_action %<callbacks>s`. %<remediation>s'
      MSG_JUSTIFICATION = 'Authorization opt-out requires an inline justification directive: ' \
                          '`# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.'

      PROTECTED_CALLBACKS = %i[verify_authorized verify_policy_scoped].freeze
      UNSCOPED_REMEDIATIONS = {
        %i[verify_authorized] =>
          'Use `skip_authorization` inside the specific action (or an explicit `only:` list ' \
          'for inherited/engine actions) with ' \
          '`# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.',
        %i[verify_policy_scoped] =>
          'Use `skip_policy_scope` inside the specific action, or pass an explicit `only:` list ' \
          'for inherited/engine actions with ' \
          '`# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.',
        %i[verify_authorized verify_policy_scoped] =>
          'Use `skip_authorization` (with ' \
          '`# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`) and ' \
          '`skip_policy_scope` inside the specific action, or pass an explicit `only:` list ' \
          'for inherited/engine actions with ' \
          '`# rubocop:disable GLCops/PunditSkipAuthorization -- <reason>`.'
      }.freeze

      def on_send(node)
        return unless implicit_or_self_receiver?(node)

        if node.method_name == :skip_after_action
          check_skip_after_action(node)
        elsif node.method_name == :skip_authorization && !block_call?(node)
          add_offense(node, message: MSG_JUSTIFICATION)
        end
      end
      alias_method :on_csend, :on_send

      private

      def implicit_or_self_receiver?(node)
        node.receiver.nil? || node.receiver.self_type?
      end

      def block_call?(node)
        node.parent&.any_block_type? && node.parent.send_node.equal?(node)
      end

      def check_skip_after_action(node)
        callbacks = matched_callbacks(node.arguments)
        return if callbacks.empty?

        if explicit_only_option?(node.arguments)
          add_offense(node, message: MSG_JUSTIFICATION)
        else
          labels = callbacks.map { |name| ":#{name}" }.join(', ')
          remediation = UNSCOPED_REMEDIATIONS.fetch(callbacks.sort)
          add_offense(node, message: format(MSG_UNSCOPED, callbacks: labels, remediation:))
        end
      end

      def matched_callbacks(arguments)
        arguments.filter_map do |arg|
          next unless arg.sym_type? || arg.str_type?

          sym = arg.value.to_sym
          sym if PROTECTED_CALLBACKS.include?(sym)
        end.uniq
      end

      def explicit_only_option?(arguments)
        only_pair = find_only_pair(arguments)
        return false unless only_pair

        explicit_action_list?(only_pair.value)
      end

      def find_only_pair(arguments)
        arguments.each do |arg|
          next unless arg.hash_type?

          pair = arg.pairs.find { |entry| only_key?(entry.key) }
          return pair if pair
        end
        nil
      end

      def only_key?(key_node)
        (key_node.sym_type? && key_node.value == :only) ||
          (key_node.str_type? && key_node.value == 'only')
      end

      def explicit_action_list?(value_node)
        return true if value_node.sym_type? || value_node.str_type?
        return false unless value_node.array_type? && value_node.values.any?

        value_node.values.all? { |item| item.sym_type? || item.str_type? }
      end
    end
  end
end
