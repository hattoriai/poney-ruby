# frozen_string_literal: true

module Poney
  module Rules
    # R3: a relationship's ends and data exist. R15: multiplicities. R19:
    # "deployed-on".
    class Relationships < Base
      ASSOCIATIONS = %w[association aggregation composition].freeze

      def check
        each(doc["model"]["relationships"], %w[model relationships]) do |relationship, path|
          entity(relationship["source"], path + ["source"]) +
            entity(relationship["target"], path + ["target"]) +
            each(relationship["data"], path + ["data"]) { |id, at| data_type(id, at) } +
            multiplicity(relationship, path) + deployed_on(relationship, path)
        end
      end

      private

      # R15: only the ends of an association have a multiplicity.
      def multiplicity(relationship, path)
        return [] if relationship["multiplicity"].nil? || ASSOCIATIONS.include?(relationship["kind"])

        [error(
          path + ["multiplicity"],
          %(A "#{relationship["kind"]}" relationship has no multiplicity),
          'Only an "association", "aggregation" or "composition" has a multiplicity at its ends.'
        )]
      end

      # R19: "deployed-on" runs from what runs on a node to the node.
      def deployed_on(relationship, path)
        return [] unless relationship["kind"] == "deployed-on"

        source, target = relationship.values_at("source", "target")
        issues = []
        if node?(source)
          issues << error(path + ["source"], %("#{source}" is a deployment node),
                          'A node goes inside another with "parent". "deployed-on" starts at what runs on a node.')
        end
        if entities.key?(target) && !node?(target)
          issues << error(path + ["target"], %("#{target}" is not a deployment node),
                          'Point "deployed-on" at an entity of kind "deployment-node".')
        end
        issues
      end
    end
  end
end
