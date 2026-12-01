# frozen_string_literal: true

module Poney
  module Rules
    # R1: identifiers are unique.
    class Unique < Base
      COLLECTIONS = [
        %w[model entities], %w[model relationships], %w[model dataTypes], %w[model dataRelations],
        %w[model dataFlows], %w[model behaviors], %w[model useCases], %w[views]
      ].freeze

      def check
        COLLECTIONS.flat_map { |path| duplicates(doc.dig(*path), path) }
      end
    end
  end
end
