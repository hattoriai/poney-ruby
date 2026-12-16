# frozen_string_literal: true

module Poney
  module Rules
    # The rules of one walkthrough (R13, R14).
    class Walkthrough < Base
      REF_HINT = 'Write refs as "entity:<id>", "relationship:<id>", "state:<machine>:<id>", ' \
                 '"transition:<machine>:<id>", "message:<interaction>:<id>" or "dataType:<id>#<field>".'
      NEW_SYSTEM_HINT = 'A design with no "source.base" is a new system, where everything is new. To change a ' \
                        'system that exists, give the commit it starts from in "source.base".'
      OPTIONS_HINT = 'Options are what a design considered and did not choose. Set "kind": "design", or remove them.'
      DESIGN_HINT = 'Name a design in this document by its id, or one in another document as "<file>#<id>".'

      def initialize(index, walkthrough, path)
        super(index)
        @walkthrough = walkthrough
        @path = path
        @removed = walkthrough["removed"]
        @gone = Set.new(
          @removed["entities"].map { |e| "entity:#{e["id"]}" } +
          @removed["relationships"].map { |r| "relationship:#{r["id"]}" } +
          @removed["transitions"].map { |t| "transition:#{t["stateMachine"]}:#{t["transition"]["id"]}" }
        )
      end

      def check
        removed_rules(@path + ["removed"]) +
          kind_rules +
          view_ref(@walkthrough["overview"], @path + ["overview"]) +
          each(@walkthrough["marks"], @path + ["marks"]) do |mark, at|
            known_ref(mark["ref"], at + ["ref"]) + mark_state(mark, at)
          end +
          each(@walkthrough["scenes"], @path + ["scenes"]) { |scene, at| scene(scene, at) }
      end

      private

      def kind = @walkthrough["kind"]
      def change? = kind == "change"
      def tour? = kind == "tour"
      def design? = kind == "design"

      # A design that starts from no commit describes a new system.
      def new_system? = design? && @walkthrough.dig("source", "base").to_s.empty?

      # What the change removes is not in the model, and its ends are.
      def removed_rules(path)
        gone_entities = Set.new(@removed["entities"].map { |e| e["id"] })

        each(@removed["entities"], path + ["entities"]) { |entity, at| still_in_model(entity, entities, at) } +
          each(@removed["relationships"], path + ["relationships"]) do |relationship, at|
            still_in_model(relationship, relationships, at) + removed_ends(relationship, gone_entities, at)
          end +
          each(@removed["transitions"], path + ["transitions"]) { |transition, at| removed_transition(transition, at) }
      end

      def still_in_model(element, model, path)
        return [] unless model.key?(element["id"])

        [error(path + ["id"], %("#{element["id"]}" is removed but still in the model))]
      end

      # A removed relationship's ends are in the model, or removed too.
      def removed_ends(relationship, gone_entities, path)
        %w[source target].filter_map do |side|
          next if entities.key?(relationship[side]) || gone_entities.include?(relationship[side])

          error(path + [side], %(Unknown entity "#{relationship[side]}"))
        end
      end

      def removed_transition(transition, path)
        machine = find_behavior(transition["stateMachine"], "state-machine")
        if machine.nil?
          return [error(path + ["stateMachine"],
                        %(Unknown state machine "#{transition["stateMachine"]}"))]
        end

        %w[from to].filter_map do |side|
          state = transition["transition"][side]
          error(path + ["transition", side], %(Unknown state "#{state}")) unless item?(machine, "states", state)
        end
      end

      # R14: what each kind of walkthrough has.
      def kind_rules = story + tour_marks + new_system + options + design_built

      # A change says how it was before and how it is after, and so does a design
      # of a system that exists.
      def story
        return [] if tour? || new_system?

        story = @walkthrough["story"]
        %w[before after].filter_map do |side|
          next unless story[side].nil? || story[side] == ""

          error(@path + ["story", side], %(A #{kind} walkthrough needs "story.#{side}"), story_hint(side))
        end
      end

      def story_hint(side)
        return "Say in one line how the system is #{side} the design." if design?

        %(Say in one line how it is #{side} the change, or set "kind": "tour" for a tour of code as it is.)
      end

      def tour_marks
        return [] unless tour?

        each(@walkthrough["marks"], @path + ["marks"]) do |_mark, at|
          [error(at, "A tour has no marks", 'A tour shows code as it is. Remove the marks, or set "kind": "change".')]
        end
      end

      # In a new system everything is new, so nothing is marked or removed.
      def new_system
        return [] unless new_system?

        each(@walkthrough["marks"], @path + ["marks"]) do |_mark, at|
          [error(at, "A design of a new system has no marks", NEW_SYSTEM_HINT)]
        end + %w[entities relationships transitions].flat_map do |list|
          each(@removed[list], @path + ["removed", list]) do |_element, at|
            [error(at, "A design of a new system removes nothing", NEW_SYSTEM_HINT)]
          end
        end
      end

      def options
        path = @path + ["options"]

        each(@walkthrough["options"], path) do |_option, at|
          design? ? [] : [error(at, "A #{kind} has no options", OPTIONS_HINT)]
        end + each(@walkthrough["options"], path) { |option, at| view_ref(option["view"], at + ["view"]) }
      end

      # The design that a change builds: one of this document, or "<file>#<id>".
      def design_built
        design = @walkthrough.dig("source", "design")
        return [] if design.nil?

        path = @path + %w[source design]
        if !change?
          [error(path, "A #{kind} does not build a design", "Only a change names the design it builds.")]
        elsif design.include?("#")
          []
        else
          design_here(design, path)
        end
      end

      def design_here(id, path)
        target = doc["walkthroughs"].find { |walkthrough| walkthrough["id"] == id }
        return [error(path, %(Unknown walkthrough "#{id}"), DESIGN_HINT)] if target.nil?
        return [] if target["kind"] == "design"

        [error(path, %("#{id}" is a #{target["kind"]}, not a design))]
      end

      def view_ref(id, path)
        id.nil? || views.key?(id) ? [] : [error(path, %(Unknown view "#{id}"))]
      end

      def mark_state(mark, path)
        ref = Ref.parse(mark["ref"])
        return [] if ref.nil?

        removed = @gone.include?(ref.key)
        if mark["state"] == "removed" && !removed
          [error(path + ["state"], %("#{mark["ref"]}" is marked removed but is not in "removed"))]
        elsif mark["state"] != "removed" && removed
          [error(path + ["state"], %("#{mark["ref"]}" is in "removed" but marked #{mark["state"]}))]
        else
          []
        end
      end

      def scene(scene, path)
        code_as_it_is(scene, path) +
          view_ref(scene["view"], path + ["view"]) +
          each(scene["focus"], path + ["focus"]) { |key, at| known_ref(key, at) } +
          refs(scene["callouts"], "target", path + ["callouts"]) +
          refs(scene["trace"], "ref", path + ["trace"]) +
          refs(scene["effects"], "target", path + ["effects"]) +
          refs(scene["badges"], "target", path + ["badges"])
      end

      def refs(list, key, path)
        each(list, path) { |item, at| known_ref(item[key], at + [key]) }
      end

      # A tour and a design show code as it is: only unchanged lines.
      def code_as_it_is(scene, path)
        return [] if change?

        scene["code"].each_with_index.flat_map do |code, k|
          code["hunks"].each_with_index.flat_map do |hunk, i|
            hunk["lines"].each_with_index.filter_map do |line, j|
              next if line["kind"] == "ctx"

              error(path + ["code", k, "hunks", i, "lines", j, "kind"],
                    %(#{no_diff}, but this line is "#{line["kind"]}"),
                    'Show an excerpt with "start" and "text", or use "ctx" lines.')
            end
          end
        end
      end

      def no_diff = tour? ? "A tour shows code as it is" : "A design has no diff yet"

      def known_ref(key, path)
        ref = Ref.parse(key)
        return [error(path, %("#{key}" is not a ref), REF_HINT)] if ref.nil?
        return [] if index.exists?(ref) || @gone.include?(ref.key)

        [error(path, %(Nothing in the model matches "#{key}"), did_you_mean(key, index.ref_keys(@gone), "element"))]
      end
    end
  end
end
