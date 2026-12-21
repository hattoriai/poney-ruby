# frozen_string_literal: true

module Poney
  module Rules
    # R11: a class view's members name classes of the view, and the
    # attributes, operations and literals they have, in the model or in a
    # walkthrough's "before".
    class ClassMembers < Base
      def initialize(index, view, shown, path)
        super(index)
        @view = view
        @shown = shown
        @path = path
      end

      def check
        @view["members"].sort_by(&:first).flat_map do |id, names|
          at = @path + ["members", id]
          entity = entities[id]
          if !@shown.include?(id) then [error(at, %("#{id}" is not in this view))]
          elsif entity.nil? then []
          else named(entity, index.versions(id), names, at)
          end
        end
      end

      private

      def named(entity, versions, names, at)
        all = versions.flat_map do |version|
          ((version["attributes"] || []) + (version["operations"] || [])).map { |member| member["name"] } +
            (version["literals"] || [])
        end.uniq

        names.each_with_index.filter_map do |name, j|
          next if all.include?(name)

          hint =
            if all.empty? then %(Add it to the entity's "attributes", "operations" or "literals".)
            else did_you_mean(name, all, "member")
            end
          error(at + [j], %("#{entity["name"]}" has no attribute, operation or literal "#{name}"), hint)
        end
      end
    end
  end
end
