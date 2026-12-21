# frozen_string_literal: true

module Poney
  module Rules
    # R19: a deployment view lists deployment nodes, shows what is deployed
    # on them (in the model, or in a walkthrough's "before"), and closes only
    # the nodes it shows.
    class Deployment < Base
      def initialize(index, view, path)
        super(index)
        @view = view
        @path = path
      end

      def check
        @shown = shown

        each(@view["nodes"], @path + ["nodes"]) { |id, at| entity(id, at) + node(id, at) } +
          each(@view["relationships"] || [], @path + ["relationships"]) { |id, at| relationship(id, at) } +
          each(@view["entities"] || [], @path + ["entities"]) { |id, at| entity(id, at) + deployed(id, at) } +
          each(@view["collapsed"], @path + ["collapsed"]) { |id, at| collapsed(id, at) }
      end

      private

      def node(id, at)
        return [] unless entities.key?(id) && !node?(id)

        [error(at, %("#{id}" is not a deployment node),
               "List deployment nodes here; what runs on them is shown inside them.")]
      end

      def deployed(id, at)
        return [] unless entities.key?(id) && !@shown.include?(id)

        [error(at, %("#{id}" is not deployed on a node of this view),
               %(Add a "deployed-on" relationship from it to one of the view's nodes, or remove it.))]
      end

      def collapsed(id, at)
        return [] if @shown.include?(id) && node?(id)

        [error(at, %("#{id}" is not a node of this view), "Close only deployment nodes the view shows.")]
      end

      # What a deployment view shows (§6) in any model: its nodes, the nodes
      # inside them that hold something shown, and what is deployed on them.
      # An entity deployed on several shown nodes is on the first one.
      def shown
        index.models.map { |model| shown_in(model) }.reduce(:|)
      end

      def shown_in(model)
        children = children(model)
        nodes = @view["nodes"].reduce([]) { |acc, id| add_node(model, id, acc, children) }
        node_of = first_nodes(model, Set.new(nodes))
        deployed = node_of.keys.select { |id| wanted?(model, id) }
        holders = deployed.map { |id| node_of[id] }
        inner = children.transform_values { |ids| ids.select { |id| nodes.include?(id) } }
        kept = nodes.select { |id| @view["nodes"].include?(id) || holds?(id, holders, inner, []) }

        Set.new(kept + deployed)
      end

      # The ids of the entities inside each entity.
      def children(model)
        model.model["entities"].group_by { |e| e["parent"] }.transform_values { |list| list.map { |e| e["id"] } }
      end

      # An entity of the model that the view asks for: all of them when it
      # does not list its entities.
      def wanted?(model, id)
        @wanted ||= @view["entities"] && Set.new(@view["entities"])
        model.entities.key?(id) && (@wanted.nil? || @wanted.include?(id))
      end

      # The first shown node that each entity is deployed on.
      def first_nodes(model, shown_nodes)
        model.model["relationships"].each_with_object({}) do |relationship, found|
          source = relationship["source"]
          next unless relationship["kind"] == "deployed-on" && shown_nodes.include?(relationship["target"]) &&
                      !model.node?(source) && !found.key?(source)

          found[source] = relationship["target"]
        end
      end

      def add_node(model, id, nodes, children)
        return nodes if nodes.include?(id) || !model.node?(id)

        children.fetch(id, []).reduce(nodes + [id]) { |acc, child| add_node(model, child, acc, children) }
      end

      # A node holds something shown, itself or in a node inside it. +seen+
      # stops a containment cycle, which R2 reports.
      def holds?(id, holders, inner, seen)
        holders.include?(id) ||
          (!seen.include?(id) && inner.fetch(id, []).any? { |child| holds?(child, holders, inner, [id, *seen]) })
      end
    end
  end
end
