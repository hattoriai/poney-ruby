# frozen_string_literal: true

module Poney
  module Rules
    # R17: a timeline's items are unique, name entities that exist, end after
    # they start and form a tree; events are within their item.
    class Timeline < Behavior
      def check
        items = behavior["items"]
        @by_id = items.to_h { |item| [item["id"], item] }

        duplicates(items, path + ["items"]) +
          each(items, path + ["items"]) do |item, at|
            entity(item["entity"], at + ["entity"]) +
              span(item, at) +
              each(item["events"], at + ["events"]) { |event, event_at| event(event, item, event_at) } +
              item_parent(item, at)
          end
      end

      private

      # An item ends after it starts, and an ongoing item has no end.
      def span(item, at)
        finish = item["end"]
        issues = []

        if !finish.nil? && finish < item["start"]
          issues << error(at + ["end"], %("#{item["id"]}" ends before it starts),
                          %(Make "end" #{number(item["start"])} or more, or remove it for a milestone.))
        end

        if item["ongoing"] == true && !finish.nil?
          issues << error(at + ["ongoing"], %("#{item["id"]}" is ongoing and has an end),
                          'Remove "end" for an item that has not ended, or remove "ongoing".')
        end

        issues
      end

      # An event is within its item, and a scene comes with its walkthrough.
      def event(event, item, at)
        start, finish = item.values_at("start", "end")
        issues = []

        if event["at"] < start || (!finish.nil? && event["at"] > finish)
          hint =
            if finish.nil? then "Give it a time of #{number(start)} or more."
            else "Give it a time from #{number(start)} to #{number(finish)}."
            end
          issues << error(at + ["at"], %(An event of "#{item["id"]}" is outside it), hint)
        end

        if !event["scene"].nil? && event["walkthrough"].nil?
          issues << error(at + ["scene"], "A scene without its walkthrough",
                          'Name the walkthrough the scene is in, in "walkthrough".')
        end

        issues
      end

      def item_parent(item, at)
        return [] unless item.key?("parent")

        parent = item["parent"]
        parent_at = Issue.path(at + ["parent"])
        if @by_id.key?(parent)
          inside_itself(item, @by_id, parent_at, "items")
        else
          [error(parent_at, %(Unknown item "#{parent}"), did_you_mean(parent, @by_id.keys, "item"))]
        end
      end

      # A number as JavaScript writes it: 3.0 is 3.
      def number(value)
        value.is_a?(Float) && value.finite? && value == value.truncate ? value.truncate.to_s : value.to_s
      end
    end
  end
end
