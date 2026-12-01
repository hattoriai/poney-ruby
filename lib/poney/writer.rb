# frozen_string_literal: true

require "json"

module Poney
  # @api private
  #
  # A document's records back to JSON: members in the order the format
  # lists them, optional members left out when they are nil, and open
  # hashes (+ext+, +metadata+, styles by kind) by key. The text is indented
  # by two spaces, as JavaScript's JSON.stringify(doc, null, 2) writes it,
  # so a file this library writes reads and diffs like one from the other
  # tools.
  module Writer
    # An object whose members keep their order: [[key, value], ...].
    Ordered = Struct.new(:pairs)
    private_constant :Ordered

    class << self
      # The record as JSON: hashes with string keys.
      def to_json(record) = plain(ordered(record, nil))

      # The record as JSON text, indented, with a final newline.
      def to_text(record) = "#{print(ordered(record, nil), "")}\n"

      private

      def ordered(value, type)
        if value.class.respond_to?(:poney_fields)
          # Only nil is left out: false and empty values are the document's.
          Ordered.new(value.class.poney_fields.filter_map do |name, key, field_type|
            member = value.public_send(name)
            [key, ordered(member, field_type)] unless member.nil?
          end)
        elsif type.is_a?(Array) && type.first == :list
          value.map { |item| ordered(item, type.last) }
        elsif type.is_a?(Array) && type.first == :map
          Ordered.new(value.sort_by { |k, _| k.to_s }.map { |k, v| [k.to_s, ordered(v, type.last)] })
        else
          open_json(value)
        end
      end

      # JSON the format leaves open, such as an extension's data.
      def open_json(value)
        case value
        when Hash then Ordered.new(value.map { |k, v| [k.to_s, open_json(v)] }.sort_by(&:first))
        when Array then value.map { |v| open_json(v) }
        when Symbol then value.to_s
        else value
        end
      end

      def plain(value)
        case value
        when Ordered then value.pairs.to_h { |k, v| [k, plain(v)] }
        when Array then value.map { |v| plain(v) }
        else value
        end
      end

      def print(value, indent)
        inner = "#{indent}  "
        case value
        when Ordered
          return "{}" if value.pairs.empty?

          body = value.pairs.map { |k, v| "#{inner}#{JSON.generate(k)}: #{print(v, inner)}" }
          "{\n#{body.join(",\n")}\n#{indent}}"
        when Array
          return "[]" if value.empty?

          "[\n#{value.map { |v| "#{inner}#{print(v, inner)}" }.join(",\n")}\n#{indent}]"
        else
          JSON.generate(value)
        end
      end
    end
  end
end
