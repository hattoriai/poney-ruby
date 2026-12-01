# frozen_string_literal: true

module Poney
  module Rules
    # The elements of a document by id, and what the rules ask about them.
    class Index
      attr_reader :doc, :entities, :relationships, :data_types, :data_relations, :data_flows,
                  :behaviors, :use_cases, :views

      def initialize(doc)
        @doc = doc
        model = doc["model"]
        @entities = by_id(model["entities"])
        @relationships = by_id(model["relationships"])
        @data_types = by_id(model["dataTypes"])
        @data_relations = by_id(model["dataRelations"])
        @data_flows = by_id(model["dataFlows"])
        @behaviors = by_id(model["behaviors"])
        @use_cases = by_id(model["useCases"])
        @views = by_id(doc["views"])
      end

      # The behavior with this id, if it is of this kind.
      def find_behavior(id, kind)
        behavior = @behaviors[id]
        behavior if behavior && behavior["kind"] == kind
      end

      # True when the list +key+ of a behavior has an item with this id.
      def item?(behavior, key, id)
        !behavior.nil? && behavior[key].any? { |item| item["id"] == id }
      end

      def node?(id)
        @entities[id]&.fetch("kind", nil) == "deployment-node"
      end

      def field?(type, field)
        data_type = @data_types[type]
        !data_type.nil? && data_type["fields"].any? { |f| f["name"] == field }
      end

      # Every message of an interaction, in fragments too.
      def messages(steps)
        steps.flat_map do |step|
          step["type"] == "message" ? [step] : step["branches"].flat_map { |branch| messages(branch["steps"]) }
        end
      end

      def fragments(steps)
        steps.flat_map do |step|
          next [] unless step["type"] == "fragment"

          [step, *step["branches"].flat_map { |branch| fragments(branch["steps"]) }]
        end
      end

      # True when a ref names an element of the document.
      def exists?(ref)
        case ref.kind
        when :entity then @entities.key?(ref.id)
        when :relationship then @relationships.key?(ref.id)
        when :data_relation then @data_relations.key?(ref.id)
        when :data_flow then @data_flows.key?(ref.id)
        when :use_case then @use_cases.key?(ref.id)
        when :behavior then @behaviors.key?(ref.id)
        when :data_type then data_type?(ref)
        when :group then group?(ref)
        else in_behavior?(ref)
        end
      end

      # Every ref key of a document, for suggestions.
      def ref_keys(gone)
        gone.to_a +
          @entities.keys.map { |id| "entity:#{id}" } +
          @relationships.keys.map { |id| "relationship:#{id}" } +
          @data_types.flat_map do |id, type|
            ["dataType:#{id}", *type["fields"].map do |f|
              "dataType:#{id}##{f["name"]}"
            end]
          end +
          @use_cases.keys.map { |id| "useCase:#{id}" } +
          @behaviors.flat_map { |id, behavior| ["behavior:#{id}", *behavior_keys(id, behavior)] }
      end

      private

      def by_id(items) = items.to_h { |item| [item["id"], item] }

      def data_type?(ref)
        type = @data_types[ref.id]
        !type.nil? && (ref.field.nil? || type["fields"].any? { |f| f["name"] == ref.field })
      end

      def group?(ref)
        view = @views[ref.view]
        case view && view["type"]
        when "architecture" then view["groups"].any? { |group| group["id"] == ref.id }
        when "dependency" then view["layers"].any? { |layer| layer["id"] == ref.id }
        else false
        end
      end

      def in_behavior?(ref)
        case ref.kind
        when :message then in_interaction?(ref.behavior, ref.id) { |steps| messages(steps) }
        when :fragment then in_interaction?(ref.behavior, ref.id) { |steps| fragments(steps) }
        when :activity_node then item?(find_behavior(ref.behavior, "activity"), "nodes", ref.id)
        when :activity_flow then item?(find_behavior(ref.behavior, "activity"), "flows", ref.id)
        when :state then item?(find_behavior(ref.behavior, "state-machine"), "states", ref.id)
        when :transition then item?(find_behavior(ref.behavior, "state-machine"), "transitions", ref.id)
        else false
        end
      end

      def in_interaction?(id, step_id)
        interaction = find_behavior(id, "interaction")
        !interaction.nil? && yield(interaction["steps"]).any? { |step| step["id"] == step_id }
      end

      def behavior_keys(id, behavior)
        case behavior["kind"]
        when "interaction" then messages(behavior["steps"]).map { |m| "message:#{id}:#{m["id"]}" }
        when "activity" then behavior["nodes"].map { |n| "activityNode:#{id}:#{n["id"]}" }
        when "state-machine"
          behavior["states"].map { |s| "state:#{id}:#{s["id"]}" } +
            behavior["transitions"].map { |t| "transition:#{id}:#{t["id"]}" }
        else []
        end
      end
    end
  end
end
