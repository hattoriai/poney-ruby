# frozen_string_literal: true

module Poney
  module Rules
    # The elements of a document by id, and what the rules ask about them.
    #
    # A document has more than one model: its own, and the model before each
    # change (a walkthrough's +before+). The index of one model knows where
    # its elements are (+at+, such as <tt>["walkthroughs", 0, "before"]</tt>).
    # The index of a whole document ({Index.of}) has the elements of all its
    # models, since a view names elements of any of them (R11): when two
    # models have an element with the same id, the first model's is the one.
    class Index
      attr_reader :doc, :entities, :relationships, :data_types, :data_relations, :data_flows,
                  :behaviors, :use_cases, :views

      # The index of a whole document: its model first, then the model
      # before each change.
      def self.of(doc)
        befores = doc["walkthroughs"].each_with_index.filter_map do |walkthrough, i|
          [walkthrough["before"], ["walkthroughs", i, "before"]] if walkthrough["before"]
        end
        new(doc, [[doc["model"], ["model"]], *befores])
      end

      # +models+: each model with the path of its elements, as
      # <tt>[[model, at], ...]</tt>.
      def initialize(doc, models)
        @doc = doc
        @pairs = models
        @entities = by_id("entities")
        @relationships = by_id("relationships")
        @data_types = by_id("dataTypes")
        @data_relations = by_id("dataRelations")
        @data_flows = by_id("dataFlows")
        @behaviors = by_id("behaviors")
        @use_cases = by_id("useCases")
        @views = doc["views"].to_h { |view| [view["id"], view] }
      end

      # The first model, as JSON, and the path of its elements.
      def model = @pairs.first.first
      def at = @pairs.first.last

      # The index of each model on its own, the document's first.
      def models
        @models ||= @pairs.size == 1 ? [self] : @pairs.map { |pair| Index.new(doc, [pair]) }
      end

      # The index of the model at this path, such as a walkthrough's "before".
      def model_at(path) = models.find { |model| model.at == path }

      # The entity with this id in each model that has one.
      def versions(id) = models.filter_map { |model| model.entities[id] }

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
      def ref_keys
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

      # The items of one list of each model by id. The first model with an
      # id gives the item.
      def by_id(key)
        maps = @pairs.map { |model, _at| model[key].to_h { |item| [item["id"], item] } }
        maps.reduce { |all, more| all.merge(more) { |_id, first, _later| first } }
      end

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
