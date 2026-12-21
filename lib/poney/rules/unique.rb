# frozen_string_literal: true

module Poney
  module Rules
    # R1: identifiers are unique in each list of a model.
    class Unique < Base
      LISTS = %w[entities relationships dataTypes dataRelations dataFlows behaviors useCases].freeze

      def check
        LISTS.flat_map { |list| duplicates(model[list], at + [list]) }
      end
    end
  end
end
