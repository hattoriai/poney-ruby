# frozen_string_literal: true

module Poney
  module Schema
    # @api private
    #
    # The keywords that check one value: a string, a number, a boolean or
    # null. Each gives one issue at most.
    module Scalar
      ID_HINT = %(Identifiers use lowercase letters, digits, "-", "_" and ".", and start with a letter or digit, ) +
                %(e.g. "order-service".)

      CHECKS = {
        "const" => lambda do |value, arg, at|
          Issue.error(at, "Must be #{JSON.generate(arg)}") unless value == arg
        end,
        "enum" => lambda do |value, arg, at|
          unless arg.include?(value)
            Issue.error(at, "Unknown value #{JSON.generate(value)}",
                        "Use one of: #{arg.join(", ")}.")
          end
        end,
        "pattern" => lambda do |value, arg, at|
          pattern_issue(at, value, arg) if value.is_a?(String) && !regex(arg).match?(value)
        end,
        "minLength" => lambda do |value, arg, at|
          Issue.error(at, "Must not be empty") if value.is_a?(String) && value.length < arg
        end,
        "minimum" => lambda do |value, arg, at|
          Issue.error(at, "Must be #{arg} or more") if Types.number?(value) && value < arg
        end,
        "maximum" => lambda do |value, arg, at|
          Issue.error(at, "Must be #{arg} or less") if Types.number?(value) && value > arg
        end,
        "exclusiveMinimum" => lambda do |value, arg, at|
          Issue.error(at, "Must be more than #{arg}") if Types.number?(value) && value <= arg
        end
      }.freeze

      # The issues of a value, by keyword in alphabetical order.
      def self.check(value, schema, path)
        at = Issue.path(path)
        schema.sort_by(&:first).filter_map { |keyword, arg| CHECKS[keyword]&.call(value, arg, at) }
      end

      def self.pattern_issue(at, value, pattern)
        if pattern == ID_PATTERN
          Issue.error(at, %("#{value}" is not an identifier), ID_HINT)
        else
          Issue.error(at, %("#{value}" does not match #{pattern}))
        end
      end

      def self.regex(pattern)
        REGEXES.fetch(pattern) { compile(pattern) }
      end

      # JavaScript's anchors: "^" is the start of the text and "$" its very
      # end, not of a line, nor before a final newline.
      def self.compile(pattern)
        source = pattern.sub(/\A\^/) { "\\A" }.sub(/(?<!\\)\$\z/) { "\\z" }
        # In "[a-z0-9-_.]", a "-" after a range is literal, as in JavaScript;
        # Ruby warns about it unless it is escaped.
        Regexp.new(source.gsub(/(?<=[a-zA-Z0-9]-[a-zA-Z0-9])-/) { "\\-" })
      end

      # Every pattern of the schema, compiled once when it loads.
      def self.patterns(node, found = [])
        case node
        when Hash
          node.each do |key, value|
            next if Keywords::LITERALS.include?(key)

            key == "pattern" && value.is_a?(String) ? found << value : patterns(value, found)
          end
        when Array then node.each { |value| patterns(value, found) }
        end
        found
      end

      REGEXES = patterns(SCHEMA).uniq.to_h { |pattern| [pattern, compile(pattern)] }.freeze
      private_constant :REGEXES, :ID_HINT
    end
  end
end
