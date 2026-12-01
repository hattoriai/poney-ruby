# frozen_string_literal: true

module Poney
  module Rules
    # R7–R9, R17: each behavior is well formed, by its kind.
    class Behaviors < Base
      KINDS = {
        "interaction" => Interaction,
        "activity" => Activity,
        "state-machine" => StateMachine,
        "timeline" => Timeline
      }.freeze

      def check
        each(doc["model"]["behaviors"], %w[model behaviors]) do |behavior, path|
          rules = KINDS[behavior["kind"]]
          rules ? rules.new(index, behavior, path).check : []
        end
      end
    end
  end
end
