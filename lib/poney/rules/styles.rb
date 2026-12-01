# frozen_string_literal: true

module Poney
  module Rules
    # W1: an entity kind has a style, or a default one (§7). A warning.
    class Styles < Base
      # The kinds with a default style: the published default presentation.
      STYLED_BY_DEFAULT = Schema::SCHEMA
                          .dig("definitions", "PoneyDocument", "properties", "presentation")
                          .fetch("default").fetch("kinds").keys.freeze

      def check
        styled = doc["presentation"]["kinds"]

        doc["model"]["entities"].map { |entity| entity["kind"] }.uniq
                                .reject { |kind| styled.key?(kind) || STYLED_BY_DEFAULT.include?(kind) }
                                .map do |kind|
          Issue.warning("presentation.kinds.#{kind}", %(No style for entity kind "#{kind}"; readers use a default))
        end
      end
    end
  end
end
