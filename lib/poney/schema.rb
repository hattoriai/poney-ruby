# frozen_string_literal: true

require "json"

module Poney
  # @api private
  #
  # The shape check (§9.1), read from the published JSON Schema itself,
  # data/spec/poney.schema.json (draft-07). This module interprets the
  # keywords that schema uses, and fails to load when a new schema uses one
  # it does not know, so the check never silently weakens. In one walk it
  # reports every value that does not fit, with the specification's paths,
  # and fills in the defaults: the result is the canonical form's shape.
  #
  # A union (anyOf, or oneOf: the format's oneOf branches never overlap,
  # since each fixes a different "type" or "kind") picks its branch the way
  # the format is written: objects by the member every branch fixes ("type"
  # for views and steps, "kind" for behaviors), other values by their JSON
  # type, then by trying each branch. So a view with a wrong field gets that
  # field's error, not "matches none of ten forms".
  module Schema
    SOURCE = File.expand_path("../../data/spec/poney.schema.json", __dir__)

    KNOWN = %w[type $ref properties required additionalProperties propertyNames items enum
               const anyOf oneOf allOf minItems minLength minimum maximum exclusiveMinimum
               pattern default description title $schema $id definitions].freeze

    def self.deep_freeze(value)
      case value
      when Hash then value.each_value { |v| deep_freeze(v) }
      when Array then value.each { |v| deep_freeze(v) }
      end
      value.freeze
    end

    SCHEMA = deep_freeze(JSON.parse(File.read(SOURCE)))

    Keywords.unknown(SCHEMA, KNOWN).first&.then do |path, keyword|
      raise LoadError, "#{SOURCE} uses the JSON Schema keyword #{keyword.inspect} at #{path}, " \
                       "which Poney::Schema does not interpret yet"
    end

    VERSION = SCHEMA.dig("definitions", "PoneyDocument", "properties", "poneyVersion", "const")

    ID_PATTERN = "^[a-z0-9][a-z0-9-_.]*$"

    class << self
      # The format version this schema describes.
      def version = VERSION

      # The schema, as published.
      def schema = SCHEMA

      # Checks a decoded JSON value against the schema. Returns the value
      # with every default filled in, and the problems found, in document
      # order: <tt>[value, issues]</tt>.
      def check(value)
        walk(value, SCHEMA, [])
      end

      private

      # ── The walk ──────────────────────────────────────────────────────────

      def walk(value, schema, path)
        if schema.key?("$ref")
          walk(value, References.resolve(schema["$ref"]), path)
        elsif (branches = schema["anyOf"] || schema["oneOf"])
          union(value, branches.map { |b| References.deref(b) }, path)
        elsif schema.key?("allOf")
          # Each schema in turn: the value must fit all of them.
          schema["allOf"].reduce([value, []]) do |(current, issues), sub|
            current, found = walk(current, sub, path)
            [current, issues + found]
          end
        elsif (message = Types.error(value, schema["type"]))
          [value, [Issue.error(Issue.path(path), message)]]
        else
          case value
          when Hash then object(value, schema, path)
          when Array then array(value, schema, path)
          else [value, Scalar.check(value, schema, path)]
          end
        end
      end

      def object(value, schema, path)
        properties = schema.fetch("properties", {})
        required = schema.fetch("required", [])
        extra = value.keys.reject { |k| properties.key?(k) }.sort
        map = value.dup
        issues = names(value, schema["propertyNames"], path)

        properties.sort_by(&:first).each do |key, sub|
          if map.key?(key)
            issues.concat(put_member(map, key, map[key], sub, path))
          elsif (default = References.default(sub)) != References::NONE
            issues.concat(put_member(map, key, deep_dup(default), sub, path))
          elsif required.include?(key)
            issues << Issue.error(Issue.path(path + [key]), "Required", %(Add "#{key}".))
          end
        end

        issues.concat(others(map, extra, schema.fetch("additionalProperties", true), path))
        [map, issues]
      end

      # The names of an object's members, each checked as a string value.
      def names(map, schema, path)
        return [] if schema.nil?

        map.keys.sort.flat_map { |key| walk(key, schema, path + [key])[1] }
      end

      def put_member(map, key, value, sub, path)
        map[key], found = walk(value, sub, path + [key])
        found
      end

      # Members the schema does not name: refused, checked against one schema
      # (a map from names to values), or open.
      def others(map, extra, additional, path)
        if additional == false
          extra.map do |key|
            Issue.error(Issue.path(path + [key]), %(Unknown member "#{key}"),
                        %(Remove "#{key}": this place has no such member.))
          end
        elsif additional.is_a?(Hash) && !additional.empty?
          extra.flat_map { |key| put_member(map, key, map[key], additional, path) }
        else
          []
        end
      end

      def array(list, schema, path)
        issues = []
        min = schema["minItems"]
        if min && list.size < min
          issues << Issue.error(Issue.path(path), "Needs at least #{min} #{min == 1 ? "item" : "items"}")
        end

        return [list, issues] unless schema.key?("items")

        items = schema["items"]
        list = list.each_with_index.map do |item, i|
          item, found = walk(item, items, path + [i])
          issues.concat(found)
          item
        end
        [list, issues]
      end

      # ── Unions ────────────────────────────────────────────────────────────

      def union(value, branches, path)
        candidates = branches.select { |b| Types.error(value, b["type"]).nil? || b.key?("anyOf") }

        if candidates.empty?
          types = branches.flat_map { |b| Array(b["type"]) }.uniq.join(" or ")
          [value, [Issue.error(Issue.path(path), "Expected #{types}, received #{Types.name(value)}")]]
        elsif candidates.size == 1
          walk(value, candidates.first, path)
        elsif value.is_a?(Hash) && (key = discriminator(candidates))
          by_discriminator(value, candidates, key, path)
        else
          first_fit(value, candidates, path)
        end
      end

      # The member that every object branch fixes to a different constant.
      def discriminator(branches)
        keys = branches.map do |b|
          b.fetch("properties", {}).select { |_, s| References.deref(s).key?("const") }.keys
        end
        keys.reduce { |a, b| a & b }&.min
      end

      def by_discriminator(value, branches, key, path)
        consts = branches.map { |b| References.deref(b["properties"][key]).fetch("const") }
        i = consts.index(value[key])
        return walk(value, branches[i], path) if i

        at = Issue.path(path + [key])
        issue =
          if value.key?(key)
            Issue.error(at, "Unknown #{key} #{JSON.generate(value[key])}", "Use one of: #{consts.join(", ")}.")
          else
            Issue.error(at, "Required", %(Add "#{key}": one of #{consts.join(", ")}.))
          end
        [value, [issue]]
      end

      # Values a union cannot tell apart by type: the first branch they fit.
      def first_fit(value, branches, path)
        branches.each do |branch|
          fitted, issues = walk(value, branch, path)
          return [fitted, []] if issues.empty?
        end
        [value, [no_fit(value, branches, path)]]
      end

      def no_fit(value, branches, path)
        forms = branches.filter_map do |b|
          if b.key?("enum") then b["enum"].join(", ")
          elsif b.key?("pattern") then "a value that matches #{b["pattern"]}"
          end
        end
        hint = forms.empty? ? nil : "Use one of: #{forms.join(", or ")}."
        Issue.error(Issue.path(path), "#{JSON.generate(value)} is not allowed here", hint)
      end

      # ── Copies ────────────────────────────────────────────────────────────

      def deep_dup(value)
        case value
        when Hash then value.to_h { |k, v| [k, deep_dup(v)] }
        when Array then value.map { |v| deep_dup(v) }
        else value
        end
      end
    end
  end
end
