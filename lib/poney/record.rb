# frozen_string_literal: true

module Poney
  # @api private
  #
  # The records of a document, from its canonical JSON. A record class
  # lists its members once:
  #
  #   Entity = Record.define(id: :value, source_refs: [:list, "Poney::Model::SourceRef"])
  #
  # Each member reads the JSON member of the same name in camel case
  # ("sourceRefs"). Types:
  #
  # * +:value+ — the JSON value as it is (strings, numbers, booleans,
  #   arrays of them, and hashes such as +ext+ that the format leaves open);
  # * a class name — a record, from a JSON object (a string, so a record can
  #   name one that is defined after it);
  # * <tt>[:list, type]</tt> and <tt>[:map, type]</tt> — an array, or a hash
  #   from strings, of that type.
  #
  # A union (a view, a behavior, a step) is a module whose +from_json+
  # picks the record by the member that names its form.
  #
  # +nil+ stays +nil+: in the canonical form, only optional members are
  # missing.
  #
  # Records are immutable +Data+ objects: change one with +with+, as in
  # <tt>doc.with(project: doc.project.with(name: "Kestrel"))</tt>. Every
  # member is optional in +new+, and +nil+ when it is not given.
  module Record
    def self.define(**fields, &block)
      names = fields.keys
      empty = names.to_h { |name| [name, nil] }.freeze

      klass = Data.define(*names) do
        define_method(:initialize) { |**values| super(**empty, **values) }
      end

      klass.extend(ClassMethods)
      klass.include(InstanceMethods)
      klass.instance_variable_set(:@poney_fields, fields.map { |name, type| [name, camel(name), type].freeze }.freeze)
      klass.class_eval(&block) if block
      klass
    end

    # "source_refs" is "sourceRefs".
    def self.camel(name)
      first, *rest = name.to_s.split("_")
      [first, *rest.map(&:capitalize)].join
    end

    def self.cast(value, type)
      return nil if value.nil?

      case type
      when :value then value
      when Array
        kind, inner = type
        kind == :list ? value.map { |item| cast(item, inner) } : value.to_h { |k, v| [k, cast(v, inner)] }
      when String then resolve(type).from_json(value)
      else type.from_json(value)
      end
    end

    def self.resolve(name)
      @resolved ||= {}
      @resolved[name] ||= Object.const_get(name)
    end

    # The class side of a record: its fields, and how to make one from JSON.
    module ClassMethods
      # [[name, "jsonName", type], ...] in the format's order.
      def poney_fields = @poney_fields

      def from_json(json)
        new(**poney_fields.to_h { |name, key, type| [name, Record.cast(json[key], type)] })
      end
    end

    # The JSON of a record.
    module InstanceMethods
      # The record as JSON (hashes with string keys), members in the
      # format's order. Rails' +render json:+ uses it.
      def as_json(*) = Writer.to_json(self)

      def to_json(*) = as_json.to_json(*)
    end
  end
end
