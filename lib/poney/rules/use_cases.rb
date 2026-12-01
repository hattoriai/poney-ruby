# frozen_string_literal: true

module Poney
  module Rules
    # R10: a use case names entities, behaviors and use cases that exist.
    class UseCases < Base
      def check
        each(doc["model"]["useCases"], %w[model useCases]) do |use_case, path|
          %w[actors supporting realizedBy].flat_map do |key|
            each(use_case[key], path + [key]) { |id, at| entity(id, at) }
          end +
            each(use_case["behaviors"], path + ["behaviors"]) { |id, at| known(behaviors, id, at, "behavior") } +
            each(use_case["includes"], path + ["includes"]) { |id, at| known(use_cases, id, at, "use case") }
        end
      end
    end
  end
end
