# frozen_string_literal: true

module Poney
  module Rules
    # What the rules of one behavior share.
    class Behavior < Base
      def initialize(index, behavior, path)
        super(index)
        @behavior = behavior
        @path = path
      end

      private

      attr_reader :behavior, :path

      # The links of a graph go from and to its items.
      def ends(link, ids, at, what)
        %w[from to].filter_map do |side|
          id = link[side]
          next if ids.include?(id)

          error(at + [side], %(Unknown #{what} "#{id}"), did_you_mean(id, ids, what))
        end
      end

      # An item of a tree that its own parents lead back to. An item that
      # only leads into a cycle is not in it.
      def inside_itself(item, by_id, at, what)
        return [] unless inside?(item["parent"], item["id"], by_id)

        [error(at, %("#{item["id"]}" is inside itself), %(Remove one "parent" so the #{what} form a tree.))]
      end

      def inside?(cursor, id, by_id)
        seen = []
        until cursor.nil?
          return true if cursor == id
          return false if seen.include?(cursor)

          seen << cursor
          cursor = by_id[cursor]&.fetch("parent", nil)
        end
        false
      end
    end
  end
end
