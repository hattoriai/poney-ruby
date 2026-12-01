# frozen_string_literal: true

module Poney
  module Schema
    # @api private
    #
    # The keywords of a JSON Schema that are not in +known+, with where they
    # are. Poney::Schema runs this when it loads: a schema keyword that it
    # does not interpret stops it.
    module Keywords
      CONTAINERS = %w[properties definitions].freeze
      LITERALS = %w[default const enum required].freeze

      # @return [Array<Array(String, String)>] [path, keyword] pairs
      def self.unknown(schema, known)
        walk(schema, "#", known)
      end

      def self.walk(schema, path, known)
        return [] unless schema.is_a?(Hash)

        schema.flat_map do |key, value|
          if CONTAINERS.include?(key)
            value.flat_map { |name, sub| walk(sub, "#{path}/#{key}/#{name}", known) }
          else
            here = known.include?(key) ? [] : [[path, key]]
            here + walk_value(key, value, "#{path}/#{key}", known)
          end
        end
      end

      # Literal data, not schemas.
      def self.walk_value(key, value, path, known)
        return [] if LITERALS.include?(key)

        if value.is_a?(Array)
          value.each_with_index.flat_map { |sub, i| walk(sub, "#{path}/#{i}", known) }
        else
          walk(value, path, known)
        end
      end
    end
  end
end
