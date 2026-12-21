# frozen_string_literal: true

module Poney
  module Rules
    # R1: view ids are unique. R11: a view shows elements that exist, by its
    # type: elements of the model, or of a walkthrough's "before". R18: maps.
    # R19: deployment views.
    class Views < Base
      BEHAVIOR_VIEWS = {
        "timeline" => %w[timeline timeline],
        "sequence" => %w[interaction interaction],
        "activity" => %w[activity activity],
        "state" => %w[stateMachine state-machine]
      }.freeze

      def check
        duplicates(doc["views"], ["views"]) +
          each(doc["views"], ["views"]) { |view, path| entity(view["scope"], path + ["scope"]) + view(view, path) }
      end

      private

      def view(view, path)
        case view["type"]
        when "architecture", "map", "dependency", "class" then diagram(view, path)
        when "deployment" then Deployment.new(index, view, path).check
        when *BEHAVIOR_VIEWS.keys then behavior_view(view, path)
        when "erd" then each(view["dataTypes"], path + ["dataTypes"]) { |id, at| data_type(id, at) }
        when "dataflow" then each(view["flows"], path + ["flows"]) { |id, at| known(data_flows, id, at, "data flow") }
        when "extension" then each(view["entities"], path + ["entities"]) { |id, at| entity(id, at) }
        when "usecase" then each(view["useCases"], path + ["useCases"]) do |id, at|
          known(use_cases, id, at, "use case")
        end
        else []
        end
      end

      def diagram(view, path)
        shown = Set.new(view["entities"])
        key, groups = groups(view)

        each(view["entities"], path + ["entities"]) { |id, at| entity(id, at) } +
          each(view["relationships"] || [], path + ["relationships"]) { |id, at| relationship(id, at) } +
          members(groups, shown, path + [key]) +
          (view["type"] == "map" ? MapFigure.new(index, view, shown, path).check : []) +
          (view["type"] == "class" ? ClassMembers.new(index, view, shown, path).check : []) +
          collapsed(view, shown, groups, path)
      end

      def groups(view)
        case view["type"]
        when "architecture" then ["groups", view["groups"]]
        when "dependency" then ["layers", view["layers"]]
        else ["groups", []]
        end
      end

      # Groups and layers list only entities that the view shows.
      def members(groups, shown, path)
        groups.each_with_index.flat_map do |group, j|
          group["members"].each_with_index.filter_map do |member, k|
            error(path + [j, "members", k], %("#{member}" is not in this view)) unless shown.include?(member)
          end
        end
      end

      def collapsed(view, shown, groups, path)
        case view["type"]
        when "map"
          each(view["passThrough"], path + ["passThrough"]) { |id, at| entity(id, at) } +
            each(view["collapsed"], path + ["collapsed"]) { |id, at| collapsed_on_map(view, shown, id, at) }
        when "architecture"
          each(view["collapsed"], path + ["collapsed"]) do |id, at|
            shown.include?(id) || groups.any? { |group| group["id"] == id } ? [] : [not_shown(id, at)]
          end
        else []
        end
      end

      def collapsed_on_map(view, shown, id, at)
        if !shown.include?(id)
          [not_shown(id, at)]
        elsif view["entities"].none? { |child| index.versions(child).any? { |entity| entity["parent"] == id } }
          [error(at, %("#{id}" has nothing inside it in this view),
                 'A group is an entity whose children (entities with "parent" set to it) are also in the map.')]
        else
          []
        end
      end

      def not_shown(id, at) = error(at, %("#{id}" is not in this view))

      def behavior_view(view, path)
        key, kind = BEHAVIOR_VIEWS.fetch(view["type"])
        id = view[key]
        at = path + [key]
        found = behaviors[id]

        if found.nil? then [error(at, %(Unknown behavior "#{id}"))]
        elsif found["kind"] == kind then []
        else [error(at, %("#{id}" is a #{found["kind"]}, expected #{kind}))]
        end
      end
    end
  end
end
