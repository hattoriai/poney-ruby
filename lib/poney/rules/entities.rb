# frozen_string_literal: true

module Poney
  module Rules
    # R2: an entity's parent exists, with no containment cycle. R15: class
    # members. R19: deployment nodes.
    class Entities < Base
      CLASSIFIERS = %w[class interface enumeration].freeze

      def check
        each(doc["model"]["entities"], %w[model entities]) do |entity, path|
          entity(entity["parent"], path + ["parent"]) + cycle(entity, path) +
            members_of(entity, path) + node_parent(entity, path)
        end
      end

      private

      def cycle(entity, path)
        seen = Set[entity["id"]]
        cursor = entities[entity["parent"]]

        until cursor.nil?
          if seen.include?(cursor["id"])
            return [error(path + ["parent"],
                          %(Containment cycle through "#{cursor["id"]}"))]
          end

          seen << cursor["id"]
          cursor = entities[cursor["parent"]]
        end
        []
      end

      # R15: members belong to classes, interfaces and enumerations; literals
      # to enumerations; only a class is abstract.
      def members_of(entity, path)
        [members(entity, path), literals(entity, path), abstract(entity, path)].compact
      end

      def members(entity, path)
        return if CLASSIFIERS.include?(entity["kind"]) || !(entity["attributes"] || entity["operations"])

        error(
          path + [entity["attributes"] ? "attributes" : "operations"],
          "A #{entity["kind"]} has no attributes or operations",
          'Only a "class", an "interface" or an "enumeration" has attributes and operations. ' \
          "Change the kind, or remove them."
        )
      end

      def literals(entity, path)
        return unless entity["literals"] && entity["kind"] != "enumeration"

        error(
          path + ["literals"],
          "A #{entity["kind"]} has no literals",
          'Only an "enumeration" has literals. Change the kind to "enumeration", or remove them.'
        )
      end

      def abstract(entity, path)
        return if entity["abstract"].nil? || entity["kind"] == "class"

        error(path + ["abstract"], "Only a class is abstract", 'Remove "abstract", or change the kind to "class".')
      end

      # R19: a deployment node is inside a deployment node, or at the top.
      def node_parent(entity, path)
        parent = entity["parent"]
        return [] unless entity["kind"] == "deployment-node" && parent.is_a?(String)

        holder = entities[parent]
        return [] if holder.nil? || holder["kind"] == "deployment-node"

        [error(
          path + ["parent"],
          %(A deployment node is inside "#{parent}", which is not a deployment node),
          "Put a deployment node inside another deployment node, or at the top. " \
          'Say what runs on it with a "deployed-on" relationship.'
        )]
      end
    end
  end
end
