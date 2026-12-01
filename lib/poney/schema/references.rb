# frozen_string_literal: true

module Poney
  module Schema
    # @api private
    #
    # The schemas that "$ref" names, and the defaults they give.
    module References
      # What #default gives when a schema has no default: nil is a default.
      NONE = Object.new.freeze

      RESOLVED = {} # rubocop:disable Style/MutableConstant -- a cache: same value for a key
      private_constant :RESOLVED

      module_function

      # The default of a schema, through references, or NONE.
      def default(schema)
        if schema.key?("default") then schema["default"]
        elsif schema.key?("$ref") then default(resolve(schema["$ref"]))
        elsif schema["allOf"]&.size == 1 then default(schema["allOf"].first)
        else NONE
        end
      end

      # The schema a reference names. A lone schema in allOf is that schema.
      def deref(schema)
        if schema.key?("$ref") then deref(resolve(schema["$ref"]))
        elsif schema["allOf"]&.size == 1 then deref(schema["allOf"].first)
        else schema
        end
      end

      # A JSON Pointer into this schema: "#/definitions/PoneyDocument/…".
      def resolve(ref)
        RESOLVED[ref] ||= ref.delete_prefix("#").split("/").reject(&:empty?).reduce(SCHEMA) do |node, segment|
          segment = segment.gsub("~1", "/").gsub("~0", "~")
          node.is_a?(Array) ? node.fetch(Integer(segment)) : node.fetch(segment)
        end
      end
    end
  end
end
