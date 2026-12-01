# frozen_string_literal: true

module Poney
  module Rules
    # R8: an activity's nodes are unique, their performers exist, it has one
    # start node, and its flows join its nodes.
    class Activity < Behavior
      def check
        nodes = behavior["nodes"]
        ids = Set.new(nodes.map { |node| node["id"] })

        duplicates(nodes, path + ["nodes"]) +
          each(nodes, path + ["nodes"]) { |node, at| entity(node["performedBy"], at + ["performedBy"]) } +
          one_start(nodes) +
          each(behavior["flows"], path + ["flows"]) { |flow, at| ends(flow, ids, at, "node") }
      end

      private

      def one_start(nodes)
        return [] if nodes.one? { |node| node["kind"] == "initial" }

        [error(path + ["nodes"], "A process needs exactly one start node")]
      end
    end
  end
end
