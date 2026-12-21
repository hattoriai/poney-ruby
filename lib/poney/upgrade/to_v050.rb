# frozen_string_literal: true

module Poney
  module Upgrade
    # @api private
    #
    # 0.4.0 → 0.5.0 (§11), the model before a change: a change, and a design
    # with "source.base", holds the system before it as a model of its own,
    # "before", in place of "removed". Each one:
    #
    # 1. gets "before": the model without the elements its marks call new,
    #    with the elements of "removed" (a removed transition goes back to
    #    its state machine). A step inside a new fragment stays, in the
    #    fragment's place;
    # 2. loses each element of "before" that names an element it no longer
    #    has ({Prune});
    # 3. gives each mark the state that the two models give;
    # 4. adds each removed entity and relationship to the map, class,
    #    deployment and extension views it shows that list them, so the
    #    picture before the change still has it.
    #
    # "removed" goes from every walkthrough. A tour and a design of a new
    # system have no "before".
    module ToV050
      # The views that list the entities and relationships they draw.
      LISTING = %w[map class deployment extension].freeze
      # The lists of a model whose items a ref names as "<kind>:<id>".
      LISTS = { "entity" => "entities", "relationship" => "relationships", "dataType" => "dataTypes",
                "dataRelation" => "dataRelations", "dataFlow" => "dataFlows", "useCase" => "useCases" }.freeze
      # The lists of a behavior whose items a ref names as "<kind>:<behavior>:<id>".
      INSIDE = { "activityNode" => "nodes", "activityFlow" => "flows", "state" => "states",
                 "transition" => "transitions" }.freeze

      class << self
        def upgrade(input)
          doc = copy(input)
          doc["poneyVersion"] = "0.5.0"
          model = doc["model"].is_a?(Hash) ? doc["model"] : {}
          views = list(doc["views"]).to_h { |view| [view["id"], view] }
          list(doc["walkthroughs"]).each { |walkthrough| upgrade_walkthrough(walkthrough, model, views) }
          doc
        end

        private

        def upgrade_walkthrough(walkthrough, model, views)
          removed = walkthrough.delete("removed")
          removed = {} unless removed.is_a?(Hash)
          return unless before?(walkthrough)

          marks = list(walkthrough["marks"])
          added = Set.new(marks.select { |mark| mark["state"] == "new" }.map { |mark| mark["ref"] })
          before = walkthrough["before"] = model_before(model, added, removed)
          restate(marks, ref_keys(before), ref_keys(model))
          show_removed(walkthrough, views, removed)
        end

        # A change, and a design of a system that exists.
        def before?(walkthrough)
          source = walkthrough["source"].is_a?(Hash) ? walkthrough["source"] : {}
          case walkthrough["kind"] || "change"
          when "tour" then false
          when "design" then !blank?(source["base"])
          else true
          end
        end

        # The model without what is new, with what was removed, and with
        # every reference that still resolves.
        def model_before(model, added, removed)
          before = copy(model)
          LISTS.each { |kind, key| before[key] = without_new(before[key], "#{kind}:", added) }
          %w[entities relationships].each { |key| before[key] += list(removed[key]) }
          before["dataTypes"] = before["dataTypes"].map { |type| type.merge("fields" => old_fields(type, added)) }
          transitions = list(removed["transitions"])
          before["behaviors"] = without_new(before["behaviors"], "behavior:", added).map do |behavior|
            behavior_before(behavior, added, transitions)
          end
          Prune.call(before).reject { |_key, value| value.is_a?(Array) && value.empty? }
        end

        def without_new(items, prefix, added)
          list(items).reject { |item| added.include?("#{prefix}#{item["id"]}") }
        end

        def old_fields(type, added)
          list(type["fields"]).reject { |field| added.include?(field_key(type, field)) }
        end

        def field_key(type, field) = "dataType:#{type["id"]}##{field["name"]}"

        def behavior_before(behavior, added, transitions)
          id = behavior["id"]
          case behavior["kind"]
          when "interaction"
            behavior.merge("steps" => without_new_steps(list(behavior["steps"])) do |step|
              added.include?("#{step_kind(step)}:#{id}:#{step["id"]}")
            end)
          when "activity"
            behavior.merge("nodes" => without_new(behavior["nodes"], "activityNode:#{id}:", added),
                           "flows" => without_new(behavior["flows"], "activityFlow:#{id}:", added))
          when "state-machine"
            back = transitions.select { |t| t["stateMachine"] == id }.map { |t| t["transition"] }.grep(Hash)
            behavior.merge("states" => without_new(behavior["states"], "state:#{id}:", added),
                           "transitions" => without_new(behavior["transitions"], "transition:#{id}:", added) + back)
          else behavior
          end
        end

        # The steps without the new ones. The steps of a new fragment stay,
        # in its place.
        def without_new_steps(steps, &new_step)
          steps.flat_map do |step|
            next(new_step.call(step) ? [] : [step]) unless step["type"] == "fragment"

            branches = list(step["branches"]).map do |branch|
              branch.merge("steps" => without_new_steps(list(branch["steps"]), &new_step))
            end
            new_step.call(step) ? branches.flat_map { |branch| branch["steps"] } : [step.merge("branches" => branches)]
          end
        end

        # Each mark of an element in one model or both gets the state that
        # the two models give.
        def restate(marks, was, now)
          marks.each do |mark|
            ref = mark["ref"].is_a?(String) ? mark["ref"] : ""
            before = was.include?(ref)
            after = now.include?(ref)
            if after && !before then mark["state"] = "new"
            elsif before && !after then mark["state"] = "removed"
            elsif before && after && mark["state"] != "changed" then mark["state"] = "changed"
            end
          end
        end

        # The views that drew the removed entities and relationships list
        # them.
        def show_removed(walkthrough, views, removed)
          gone = list(removed["entities"]).map { |entity| entity["id"] }
          gone_lines = list(removed["relationships"]).map { |relationship| relationship["id"] }
          return if gone.empty? && gone_lines.empty?

          shown(walkthrough, views).each do |view|
            next unless LISTING.include?(view["type"])

            # An extension view that lists no entities draws them all.
            add_missing(view["entities"], gone) if view["entities"].is_a?(Array) && !view["entities"].empty?
            add_missing(view["relationships"], gone_lines) if view["relationships"].is_a?(Array)
          end
        end

        # The views a walkthrough shows: its overview and those of its
        # scenes, by id or written there.
        def shown(walkthrough, views)
          [walkthrough["overview"], *list(walkthrough["scenes"]).map { |scene| scene["view"] }]
            .map { |view| view.is_a?(String) ? views[view] : view }
            .grep(Hash)
        end

        def add_missing(ids, more)
          more.each { |id| ids << id unless ids.include?(id) }
        end

        # Every ref key of a model as JSON, as marks name its elements.
        def ref_keys(model)
          Set.new(
            LISTS.flat_map { |kind, key| list(model[key]).map { |item| "#{kind}:#{item["id"]}" } } +
            list(model["dataTypes"]).flat_map { |type| list(type["fields"]).map { |field| field_key(type, field) } } +
            list(model["behaviors"]).flat_map { |behavior| behavior_keys(behavior) }
          )
        end

        def behavior_keys(behavior)
          id = behavior["id"]
          steps = behavior["kind"] == "interaction" ? step_keys(behavior["steps"], id) : []
          ["behavior:#{id}", *steps] +
            INSIDE.flat_map { |kind, key| list(behavior[key]).map { |item| "#{kind}:#{id}:#{item["id"]}" } }
        end

        def step_keys(steps, id)
          list(steps).flat_map do |step|
            ["#{step_kind(step)}:#{id}:#{step["id"]}",
             *list(step["branches"]).flat_map { |branch| step_keys(branch["steps"], id) }]
          end
        end

        def step_kind(step) = step["type"] == "fragment" ? "fragment" : "message"

        # The objects of a list: a value that is not a list has none.
        def list(value) = value.is_a?(Array) ? value.grep(Hash) : []

        # JSON's false values, as the reference reader reads them.
        def blank?(value) = value.nil? || value == false || value == "" || (value.is_a?(Numeric) && value.zero?)

        def copy(value)
          case value
          when Hash then value.to_h { |k, v| [k, copy(v)] }
          when Array then value.map { |v| copy(v) }
          else value
          end
        end
      end
    end
  end
end
