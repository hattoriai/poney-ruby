# frozen_string_literal: true

module Poney
  # A reference to one element of a document, as walkthroughs write it
  # (§5.8): <tt>"<kind>:<id>"</tt>, <tt>"<kind>:<behavior>:<id>"</tt> for the
  # parts of a behavior, <tt>"group:<view>:<id>"</tt> for a group of a view,
  # and <tt>"dataType:<id>#<field>"</tt> for a field.
  #
  #   Poney::Ref.parse("transition:order-lifecycle:t-retry")
  #   #=> #<data Poney::Ref kind=:transition, id="t-retry", behavior="order-lifecycle", view=nil, field=nil>
  #
  #   Poney::Ref.new(kind: :data_type, id: "orders", field: "status").to_s
  #   #=> "dataType:orders#status"
  #
  # Kinds are symbols in snake case (+:data_type+, +:use_case+); the text
  # form keeps the format's names (+dataType+, +useCase+).
  Ref = Data.define(:kind, :id, :behavior, :view, :field) do
    def initialize(kind:, id:, behavior: nil, view: nil, field: nil)
      super
    end

    simple = {
      "entity" => :entity,
      "relationship" => :relationship,
      "useCase" => :use_case,
      "dataFlow" => :data_flow,
      "dataRelation" => :data_relation,
      "behavior" => :behavior
    }.freeze
    in_behavior = {
      "message" => :message,
      "fragment" => :fragment,
      "state" => :state,
      "transition" => :transition,
      "activityNode" => :activity_node,
      "activityFlow" => :activity_flow
    }.freeze

    const_set(:SIMPLE, simple)
    const_set(:IN_BEHAVIOR, in_behavior)
    const_set(:NAMES, simple.merge(in_behavior).invert.merge(data_type: "dataType", group: "group").freeze)

    # Parses a ref key. Text that is not a ref gives +nil+.
    # @return [Poney::Ref, nil]
    def self.parse(text)
      return nil unless text.is_a?(String)

      kind, *rest = text.split(":", -1)
      return nil if rest.empty?

      if self::SIMPLE.key?(kind) then simple(self::SIMPLE[kind], rest.join(":"))
      elsif kind == "dataType" then data_type(rest.join(":"))
      elsif rest.size > 1 then nested(kind, rest.first, rest.drop(1).join(":"))
      end
    end

    def self.simple(kind, id)
      new(kind: kind, id: id) unless id.empty?
    end

    def self.data_type(text)
      return nil if text.empty?

      id, field = text.split("#", 2)
      new(kind: :data_type, id: id, field: field.nil? || field.empty? ? nil : field)
    end

    # A ref inside a view (a group) or inside a behavior.
    def self.nested(kind, holder, id)
      if kind == "group" then new(kind: :group, view: holder, id: id)
      elsif self::IN_BEHAVIOR.key?(kind) then new(kind: self::IN_BEHAVIOR[kind], behavior: holder, id: id)
      end
    end
    private_class_method :simple, :data_type, :nested

    # Parses a ref key, or raises +ArgumentError+.
    def self.parse!(text)
      parse(text) or raise ArgumentError, "#{text.inspect} is not a Poney ref"
    end

    # The text form of a ref.
    def key
      case kind
      when :data_type then field ? "dataType:#{id}##{field}" : "dataType:#{id}"
      when :group then "group:#{view}:#{id}"
      else behavior ? "#{self.class::NAMES.fetch(kind)}:#{behavior}:#{id}" : "#{self.class::NAMES.fetch(kind)}:#{id}"
      end
    end

    alias_method :to_s, :key
  end
end
