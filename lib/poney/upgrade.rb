# frozen_string_literal: true

module Poney
  # @api private
  #
  # Brings a document written for an earlier version of the format to the
  # current one (§11): a reader must open 0.1.0, 0.2.0, 0.3.0 and 0.4.0
  # documents as they are.
  #
  # 0.4.0 → 0.5.0: a change holds the model of the system before it,
  # "before", in place of "removed" ({ToV050}).
  #
  # 0.3.0 → 0.4.0 only adds to the format (design walkthroughs): the version
  # changes, and nothing else.
  #
  # 0.2.0 → 0.3.0 only adds to the format (class diagrams, native apps,
  # repositories, figures, timelines, deployment): the version changes, and
  # nothing else.
  #
  # 0.1.0 → 0.2.0, the names that follow the industry's terms:
  # * entity kinds "module" → "component" (C4), "queue" → "message-broker",
  #   with their styles; the old default labels are renamed too;
  # * data relation ends (crow's foot) "one" → "exactly-one",
  #   "many" → "zero-or-many";
  # * use cases (UML): model.capabilities → model.useCases, the use case
  #   view's "capabilities" → "useCases", refs "capability:…" → "useCase:…";
  # * activities (UML): behavior kind "process" → "activity", the activity
  #   view's "process" → "activity", nodes "start"/"end" → "initial"/"final";
  # * states: kind "normal" → "state";
  # * the tone "poney" → "accent", the view category "capabilities" →
  #   "use-cases".
  module Upgrade
    ENTITY_KINDS = { "module" => "component", "queue" => "message-broker" }.freeze
    OLD_LABELS = { "module" => %w[Module Component], "queue" => ["Event bus", "Message broker"] }.freeze
    CARDINALITIES = { "one" => "exactly-one", "many" => "zero-or-many" }.freeze
    NODE_KINDS = { "start" => "initial", "end" => "final" }.freeze

    class << self
      # The document in the current version: unchanged when it is current,
      # or not of an earlier version.
      def upgrade(doc)
        return doc unless doc.is_a?(Hash)

        case doc["poneyVersion"]
        when "0.1.0" then upgrade(to_v020(doc))
        when "0.2.0", "0.3.0" then upgrade(doc.merge("poneyVersion" => "0.4.0"))
        when "0.4.0" then ToV050.upgrade(doc)
        else doc
        end
      end

      private

      def to_v020(doc)
        doc = doc.merge("poneyVersion" => "0.2.0")
        doc = update_model(doc)
        doc = update_presentation(doc)
        doc = update_views(doc)
        rename_deep(doc, nil)
      end

      def update_model(doc)
        model = doc["model"]
        return doc unless model.is_a?(Hash)

        model = update_list(model, "entities") { |e| update_string(e, "kind") { |k| ENTITY_KINDS.fetch(k, k) } }
        model = update_list(model, "dataRelations") do |r|
          %w[fromCardinality toCardinality].reduce(r) do |acc, side|
            update_string(acc, side) { |c| CARDINALITIES.fetch(c, c) }
          end
        end
        model = rename_key(model, "capabilities", "useCases")
        model = update_list(model, "behaviors") { |b| update_behavior(b) }
        doc.merge("model" => model)
      end

      def update_behavior(behavior)
        case behavior["kind"]
        when "process"
          update_list(behavior.merge("kind" => "activity"), "nodes") do |n|
            update_string(n, "kind") { |k| NODE_KINDS.fetch(k, k) }
          end
        when "state-machine"
          update_list(behavior, "states") { |s| update_string(s, "kind") { |k| k == "normal" ? "state" : k } }
        else behavior
        end
      end

      def update_presentation(doc)
        presentation = doc["presentation"]
        return doc unless presentation.is_a?(Hash) && presentation["kinds"].is_a?(Hash)

        kinds = ENTITY_KINDS.reduce(presentation["kinds"]) { |acc, (from, to)| rename_kind(acc, from, to) }
        doc.merge("presentation" => presentation.merge("kinds" => kinds))
      end

      # A kind's style moves to its new name; its old default label too.
      def rename_kind(kinds, from, to)
        return kinds unless kinds.key?(from)

        style = kinds[from]
        old, new = OLD_LABELS[from]
        style = style.merge("label" => new) if style.is_a?(Hash) && style["label"] == old
        kinds.except(from).merge(to => style)
      end

      # Views, also those written inside walkthrough scenes.
      def update_views(doc)
        doc = update_list(doc, "views") { |v| update_view(v) }
        update_list(doc, "walkthroughs") do |w|
          w = update_map(w, "overview") { |v| update_view(v) }
          update_list(w, "scenes") { |s| update_map(s, "view") { |v| update_view(v) } }
        end
      end

      def update_view(view)
        view =
          case view["type"]
          when "usecase" then rename_key(view, "capabilities", "useCases")
          when "activity" then rename_key(view, "process", "activity")
          else view
          end
        view["category"] == "capabilities" ? view.merge("category" => "use-cases") : view
      end

      # Everywhere: refs "capability:…" become "useCase:…", and the tone
      # "poney" becomes "accent".
      def rename_deep(value, key)
        case value
        when String
          if value.start_with?("capability:") then "useCase:#{value.delete_prefix("capability:")}"
          elsif value == "poney" && key == "tone" then "accent"
          else value
          end
        when Array then value.map { |v| rename_deep(v, key) }
        when Hash then value.to_h { |k, v| [k, rename_deep(v, k)] }
        else value
        end
      end

      def update_list(map, key, &fun)
        list = map[key]
        return map unless list.is_a?(Array)

        map.merge(key => list.map { |item| item.is_a?(Hash) ? fun.call(item) : item })
      end

      def update_map(map, key)
        map[key].is_a?(Hash) ? map.merge(key => yield(map[key])) : map
      end

      def update_string(map, key)
        map[key].is_a?(String) ? map.merge(key => yield(map[key])) : map
      end

      def rename_key(map, from, to)
        map.key?(from) ? map.except(from).merge(to => map[from]) : map
      end
    end
  end
end
