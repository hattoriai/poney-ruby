# frozen_string_literal: true

module Poney
  module Schema
    # @api private
    #
    # JSON's types, as JSON Schema names them.
    module Types
      module_function

      # nil when the value has the type, or the message.
      def error(value, types)
        return nil if types.nil?

        if types.is_a?(Array)
          return nil if types.any? { |type| type?(value, type) }

          "Expected #{types.join(" or ")}, received #{name(value)}"
        else
          type?(value, types) ? nil : "Expected #{types}, received #{name(value)}"
        end
      end

      def type?(value, type)
        case type
        when "object" then value.is_a?(Hash)
        when "array" then value.is_a?(Array)
        when "string" then value.is_a?(String)
        when "boolean" then [true, false].include?(value)
        when "null" then value.nil?
        when "number" then number?(value)
        when "integer" then integer?(value)
        else false
        end
      end

      def number?(value) = value.is_a?(Integer) || value.is_a?(Float)

      # JSON has one number type: 2.0 is an integer, as in JavaScript.
      def integer?(value)
        value.is_a?(Integer) || (value.is_a?(Float) && value.finite? && value == value.truncate)
      end

      def name(value)
        case value
        when Hash then "object"
        when Array then "array"
        when String then "string"
        when true, false then "boolean"
        when nil then "null"
        else "number"
        end
      end
    end
  end
end
