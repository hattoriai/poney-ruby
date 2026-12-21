# frozen_string_literal: true

module Poney
  module Upgrade
    # @api private
    #
    # The model before a 0.4.0 change, made of the model after it, can name
    # elements that it no longer has. Each pass removes each such reference,
    # and each element that cannot be without it: a line without one of its
    # ends, a step without its participant, a behavior that no longer has
    # its first state or step. Removing an element can leave another without
    # what it needs, so passes run until nothing changes.
    class Prune
      # Prunes a model, as JSON, in place, and returns it.
      def self.call(model)
        loop do
          was = Marshal.load(Marshal.dump(model))
          new(model).pass
          return model if model == was
        end
      end

      def initialize(model)
        @model = model
        @entities = ids("entities")
        @relationships = ids("relationships")
        @tables = list(model["dataTypes"]).to_h { |type| [type["id"], type] }
      end

      def pass
        list(@model["entities"]).each { |entity| drop_missing(entity, "parent", @entities) }
        @model["relationships"] = relationships
        data_types
        @model["dataRelations"] = data_relations
        @model["dataFlows"] = data_flows
        @model["behaviors"] = list(@model["behaviors"]).flat_map { |behavior| behavior(behavior) }
        @model["useCases"] = use_cases
      end

      private

      def relationships
        list(@model["relationships"])
          .select { |r| @entities.include?(r["source"]) && @entities.include?(r["target"]) }
          .map { |r| r["data"].is_a?(Array) ? r.merge("data" => only(r["data"], @tables)) : r }
      end

      def data_types
        list(@model["dataTypes"]).each do |type|
          drop_missing(type, "ownedBy", @entities)
          drop_missing(type, "storedIn", @entities)
          list(type["fields"]).each do |field|
            ref = field["references"]
            field.delete("references") if ref.is_a?(Hash) && !field?(ref["dataType"], ref["field"])
          end
        end
      end

      def data_relations
        list(@model["dataRelations"]).select { |r| @tables.key?(r["from"]) && @tables.key?(r["to"]) }.each do |r|
          r.delete("via") if r.key?("via") && [r["from"], r["to"]].none? { |id| field?(id, r["via"]) }
        end
      end

      # A data flow whose data all goes, goes too.
      def data_flows
        flows = list(@model["dataFlows"]).select do |flow|
          @entities.include?(flow["source"]) && @entities.include?(flow["target"])
        end
        flows.each { |flow| drop_missing(flow, "via", @relationships) }
        flows.map { |f| f.key?("data") ? f.merge("data" => only(f["data"], @tables)) : f }
             .reject { |f| f["data"].is_a?(Array) && f["data"].empty? }
      end

      def behavior(behavior)
        case behavior["kind"]
        when "interaction" then interaction(behavior)
        when "activity" then activity(behavior)
        when "state-machine" then state_machine(behavior)
        when "timeline"
          list(behavior["items"]).each { |item| drop_missing(item, "entity", @entities) }
          [behavior]
        else [behavior]
        end
      end

      def interaction(behavior)
        named = behavior["participants"]
        participants = Set.new(named.is_a?(Array) ? named.select { |id| @entities.include?(id) } : [])
        steps = steps(list(behavior["steps"]), participants)
        return [] unless participants.size >= 2 && !steps.empty?

        [behavior.merge("participants" => participants.to_a, "steps" => steps)]
      end

      def steps(steps, participants)
        steps.flat_map do |step|
          if step["type"] == "fragment"
            branches = list(step["branches"]).map do |branch|
              branch.merge("steps" => steps(list(branch["steps"]), participants))
            end
            branches.any? { |branch| !branch["steps"].empty? } ? [step.merge("branches" => branches)] : []
          elsif participants.include?(step["from"]) && participants.include?(step["to"])
            drop_missing(step, "relationship", @relationships)
            step["data"] = step["data"].select { |id| @tables.key?(id) } if step["data"].is_a?(Array)
            [step]
          else
            []
          end
        end
      end

      def activity(behavior)
        nodes = list(behavior["nodes"])
        nodes.each { |node| drop_missing(node, "performedBy", @entities) }
        known = Set.new(nodes.map { |node| node["id"] })
        flows = list(behavior["flows"]).select { |flow| known.include?(flow["from"]) && known.include?(flow["to"]) }
        return [] unless nodes.one? { |node| node["kind"] == "initial" } && nodes.size >= 2 && !flows.empty?

        [behavior.merge("flows" => flows)]
      end

      def state_machine(behavior)
        drop_missing(behavior, "subject", @tables)
        %w[owner enumeration].each { |key| drop_missing(behavior, key, @entities) }
        states = list(behavior["states"])
        transitions = transitions(behavior, states)
        # A choice with no way out is not a state the system had.
        kept = states.select { |state| state["kind"] != "choice" || transitions.any? { |t| t["from"] == state["id"] } }
        top = kept.one? { |state| state["kind"] == "initial" && !state.key?("parent") }
        return [] unless top && kept.size >= 2 && !transitions.empty?

        [behavior.merge("states" => kept, "transitions" => transitions)]
      end

      # The transitions between the states of a machine. A state's parent
      # is one of its states.
      def transitions(behavior, states)
        known = Set.new(states.map { |state| state["id"] })
        states.each { |state| drop_missing(state, "parent", known) }
        transitions = list(behavior["transitions"]).select { |t| known.include?(t["from"]) && known.include?(t["to"]) }
        transitions.each { |transition| drop_missing(transition, "triggeredBy", @entities) }
      end

      # A use case names only what is left; one with no actor goes.
      def use_cases
        known = { "actors" => @entities, "supporting" => @entities, "realizedBy" => @entities,
                  "behaviors" => ids("behaviors"), "includes" => ids("useCases") }
        use_cases = list(@model["useCases"]).map do |use_case|
          known.reduce(use_case) { |acc, (key, ids)| acc.key?(key) ? acc.merge(key => only(acc[key], ids)) : acc }
        end
        use_cases.select { |use_case| use_case["actors"].is_a?(Array) && !use_case["actors"].empty? }
      end

      def ids(key) = Set.new(list(@model[key]).map { |item| item["id"] })

      def field?(type, name) = list(@tables[type]&.fetch("fields", nil)).any? { |field| field["name"] == name }

      # A reference to an element that is not there goes.
      def drop_missing(item, key, known)
        item.delete(key) if item.key?(key) && !known.include?(item[key])
      end

      # Of a list, the members that are known; another value stays.
      def only(value, known) = value.is_a?(Array) ? value.select { |id| known.include?(id) } : value

      def list(value) = value.is_a?(Array) ? value.grep(Hash) : []
    end
  end
end
