# frozen_string_literal: true

module Poney
  module Rules
    # The rules of one walkthrough (R13, R14, R20). A change, and a design
    # of a system that exists, has two models: the document's model is the
    # system after the change, and its "before" the system before it.
    class Walkthrough < Base
      REF_HINT = 'Write refs as "entity:<id>", "relationship:<id>", "state:<machine>:<id>", ' \
                 '"transition:<machine>:<id>", "message:<interaction>:<id>" or "dataType:<id>#<field>".'
      NEW_SYSTEM_HINT = 'A design with no "source.base" is a new system, where everything is new. To change a ' \
                        'system that exists, give the commit it starts from in "source.base".'
      OPTIONS_HINT = 'Options are what a design considered and did not choose. Set "kind": "design", or remove them.'
      DESIGN_HINT = 'Name a design in this document by its id, or one in another document as "<file>#<id>".'
      BEFORE_HINT = 'Write the model of the system before the change in "before": the elements the walkthrough ' \
                    "shows, as they were. An element that stays keeps its id."
      MARK_HINT = 'Poney finds what is new, changed and removed from "before" and the model. Give a mark only for ' \
                  "a note, or to mark as changed an element whose description stayed the same."

      def initialize(index, walkthrough, path)
        super(index)
        @walkthrough = walkthrough
        @path = path
        # The model after the change, and the model before it, if any.
        @now = index.models.first
        @was = index.model_at(path + ["before"])
      end

      def check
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

      # R14: what each kind of walkthrough has. R20: the two models agree.
      def kind_rules
        story + needs_before + tour + new_system +
          (@was ? SameEnds.new(@was, @now).check : []) +
          options + design_built
      end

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

      # A change, and a design of a system that exists, holds the model of
      # the system before it.
      def needs_before
        return [] if tour? || new_system? || @was

        [error(@path + ["before"], %(A #{kind} walkthrough needs "before"), BEFORE_HINT)]
      end

      def tour
        return [] unless tour?

        hint = 'A tour shows code as it is. Remove the marks, or set "kind": "change".'
        each(@walkthrough["marks"], @path + ["marks"]) { |_mark, at| [error(at, "A tour has no marks", hint)] } +
          no_before('A tour has no "before"', 'A tour shows code as it is. Remove "before", or set "kind": "change".')
      end

      # In a new system everything is new, so nothing is marked, and there is
      # no system before it.
      def new_system
        return [] unless new_system?

        each(@walkthrough["marks"], @path + ["marks"]) do |_mark, at|
          [error(at, "A design of a new system has no marks", NEW_SYSTEM_HINT)]
        end + no_before('A design of a new system has no "before"', NEW_SYSTEM_HINT)
      end

      def no_before(message, hint)
        @was ? [error(@path + ["before"], message, hint)] : []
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

      # A mark agrees with the two models: new is only in the model, removed
      # only in "before", changed in both. A ref in neither is unknown.
      def mark_state(mark, path)
        ref = Ref.parse(mark["ref"])
        return [] if ref.nil? || @was.nil?

        fault = state_fault(mark["state"], @was.exists?(ref), @now.exists?(ref))
        fault ? [error(path + ["state"], %("#{mark["ref"]}" #{fault}), MARK_HINT)] : []
      end

      def state_fault(state, before, after)
        return unless before || after

        case state
        when "new" then 'is marked new but is in "before"' if before
        when "removed" then "is marked removed but is in the model" if after
        when "changed"
          return if before && after

          before ? "is marked changed but is not in the model" : 'is marked changed but is not in "before"'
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

      # A ref names an element of the model, or of the model before the change.
      def known_ref(key, path)
        ref = Ref.parse(key)
        return [error(path, %("#{key}" is not a ref), REF_HINT)] if ref.nil?
        return [] if @now.exists?(ref) || @was&.exists?(ref)

        keys = (@now.ref_keys + (@was ? @was.ref_keys : [])).uniq
        [error(path, %(Nothing in the model matches "#{key}"), did_you_mean(key, keys, "element"))]
      end
    end
  end
end
