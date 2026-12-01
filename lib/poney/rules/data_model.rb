# frozen_string_literal: true

module Poney
  module Rules
    # R4–R6: data types, data relations and data flows name what exists.
    class DataModel < Base
      def check
        model = doc["model"]

        each(model["dataTypes"], %w[model dataTypes]) { |type, path| data_type_rules(type, path) } +
          each(model["dataRelations"], %w[model dataRelations]) { |relation, path| relation_rules(relation, path) } +
          each(model["dataFlows"], %w[model dataFlows]) { |flow, path| flow_rules(flow, path) }
      end

      private

      def data_type_rules(type, path)
        entity(type["ownedBy"], path + ["ownedBy"]) + entity(type["storedIn"], path + ["storedIn"]) + fields(type, path)
      end

      def fields(type, path)
        names = Set.new
        type["fields"].each_with_index.flat_map do |field, j|
          at = path + ["fields", j]
          name = field["name"]
          duplicate = names.include?(name) ? [error(at, %(Duplicate field "#{name}" in "#{type["id"]}"))] : []
          names << name
          duplicate + foreign_key(field["references"], at)
        end
      end

      def foreign_key(ref, path)
        return [] if ref.nil?

        type, field = ref.values_at("dataType", "field")
        target = data_types[type]
        if target.nil?
          [error(path + ["references"], %(Unknown data type "#{type}"))]
        elsif target["fields"].none? { |f| f["name"] == field }
          [error(path + ["references"], %("#{type}" has no field "#{field}"))]
        else
          []
        end
      end

      def relation_rules(relation, path)
        via = relation["via"]
        via_issues =
          if via.nil? || via == "" || [relation["from"], relation["to"]].any? { |type| field?(type, via) }
            []
          else
            [error(path + ["via"], %(Neither end has field "#{via}"))]
          end

        data_type(relation["from"], path + ["from"]) + data_type(relation["to"], path + ["to"]) + via_issues
      end

      def flow_rules(flow, path)
        entity(flow["source"], path + ["source"]) +
          entity(flow["target"], path + ["target"]) +
          relationship(flow["via"], path + ["via"]) +
          each(flow["data"], path + ["data"]) { |id, at| data_type(id, at) }
      end
    end
  end
end
