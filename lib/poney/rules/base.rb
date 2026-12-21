# frozen_string_literal: true

require "forwardable"

module Poney
  module Rules
    # What every group of rules uses: an index (of one model, or of the
    # whole document), and how to say what is wrong. +check+ returns a list
    # of issues.
    class Base
      extend Forwardable

      def_delegators :@index, :doc, :model, :at, :entities, :relationships, :data_types, :data_relations,
                     :data_flows, :behaviors, :use_cases, :views, :find_behavior, :item?, :node?, :field?

      def initialize(index)
        @index = index
      end

      private

      attr_reader :index

      def error(path, message, hint = nil)
        Issue.error(path.is_a?(Array) ? Issue.path(path) : path, message, hint)
      end

      # The issues of each item of a list, at its path.
      def each(list, path)
        list.each_with_index.flat_map { |item, i| yield item, path + [i] }
      end

      def did_you_mean(value, candidates, what)
        found = Rules.suggest(value, candidates.to_a)
        if found.empty?
          "Add a #{what} with this id, or use an existing one."
        else
          "Did you mean #{found.map { |f| %("#{f}") }.join(" or ")}?"
        end
      end

      def unknown(path, what, id, candidates, add)
        error(path, %(Unknown #{what} "#{id}"), did_you_mean(id, candidates, add))
      end

      def entity(id, path)
        return [] if id.nil? || entities.key?(id)

        [unknown(path, "entity", id, entities.keys, "entity to #{Issue.path(at + ["entities"])}")]
      end

      def data_type(id, path)
        return [] if id.nil? || data_types.key?(id)

        [unknown(path, "data type", id, data_types.keys, "data type to #{Issue.path(at + ["dataTypes"])}")]
      end

      def relationship(id, path)
        return [] if id.nil? || relationships.key?(id)

        [unknown(path, "relationship", id, relationships.keys,
                 "relationship to #{Issue.path(at + ["relationships"])}")]
      end

      def known(map, id, path, what)
        map.key?(id) ? [] : [error(path, %(Unknown #{what} "#{id}"))]
      end

      # R1 within a list: each id used again is an error at its path.
      def duplicates(items, path)
        repeated(ids_at(items, path)) { |id| %(Duplicate id "#{id}") }
      end

      def ids_at(items, path)
        items.each_with_index.map { |item, i| [item["id"], path + [i, "id"]] }
      end

      # Each id used again after its first use, as an error at its path.
      def repeated(ids)
        seen = Set.new
        ids.filter_map do |id, at|
          next error(at, yield(id)) if seen.include?(id)

          seen << id
          nil
        end
      end
    end
  end
end
