# frozen_string_literal: true

module Poney
  module Rules
    # R9: a state machine's subject, owner and enumeration exist; its states
    # are unique and form a tree, each level with one initial state; a
    # choice has a way out; transitions join its states.
    class StateMachine < Behavior
      def check
        states = behavior["states"]
        @by_id = states.to_h { |state| [state["id"], state] }
        ids = Set.new(@by_id.keys)

        references +
          duplicates(states, path + ["states"]) +
          top_initial(states) +
          each(states, path + ["states"]) { |state, at| state_parent(state, at) } +
          each(states, path + ["states"]) { |state, at| choice(state, at) } +
          transitions(ids)
      end

      private

      def references
        data_type(behavior["subject"], path + ["subject"]) +
          entity(behavior["owner"], path + ["owner"]) +
          enumeration(behavior["enumeration"], path + ["enumeration"])
      end

      def transitions(ids)
        each(behavior["transitions"], path + ["transitions"]) do |transition, at|
          ends(transition, ids, at, "state") + entity(transition["triggeredBy"], at + ["triggeredBy"])
        end
      end

      # A state machine's enumeration is an entity of kind "enumeration" (R15).
      def enumeration(id, at)
        found = entities[id]
        if found.nil? then entity(id, at)
        elsif found["kind"] == "enumeration" then []
        else
          [error(at, %("#{id}" is not an enumeration),
                 'Name an entity of kind "enumeration", or remove "enumeration".')]
        end
      end

      def top_initial(states)
        return [] if states.one? { |state| state["kind"] == "initial" && !@by_id.key?(state["parent"]) }

        [error(path + ["states"], "A state machine needs exactly one initial state at its top level")]
      end

      # A state's parent is a composite state of the same machine, and no
      # state is inside itself.
      def state_parent(state, at)
        return [] unless state.key?("parent")

        parent = state["parent"]
        parent_at = Issue.path(at + ["parent"])
        holder = @by_id[parent]

        if holder.nil?
          [error(parent_at, %(Unknown state "#{parent}"), did_you_mean(parent, @by_id.keys, "state"))]
        elsif holder["kind"] != "state"
          kind = holder["kind"]
          [error(parent_at, %("#{parent}" is #{kind == "initial" ? "an" : "a"} #{kind} state),
                 'Only a state of kind "state" can hold other states.')]
        else
          inside_itself(state, @by_id, parent_at, "states") + second_initial(state, at)
        end
      end

      # A composite state has one initial state.
      def second_initial(state, at)
        return [] unless state["kind"] == "initial"

        parent = state["parent"]
        count = behavior["states"].count { |other| other["kind"] == "initial" && other["parent"] == parent }
        return [] unless count > 1

        [error(at, %("#{parent}" has more than one initial state),
               "Keep one initial state inside each composite state.")]
      end

      def choice(state, at)
        return [] unless state["kind"] == "choice"
        return [] if behavior["transitions"].any? { |transition| transition["from"] == state["id"] }

        [error(at, %(The choice "#{state["id"]}" has no transition out), "Add a transition from it for each guard.")]
      end
    end
  end
end
