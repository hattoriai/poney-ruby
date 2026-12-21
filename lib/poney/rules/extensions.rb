# frozen_string_literal: true

module Poney
  module Rules
    # §8.4: kinds, data and views of an extension name a declared extension.
    #
    # This reader knows no extension: a required one makes the document
    # invalid, an optional one is kept and reported.
    class Extensions < Base
      CORE_ENTITY_KINDS = %w[person system web-app mobile-app desktop-app service gateway database
                             cache message-broker external component interface library class
                             enumeration deployment-node].freeze
      CORE_RELATIONSHIP_KINDS = %w[uses calls reads writes reads-writes publishes subscribes
                                   depends-on implements extends association aggregation
                                   composition deployed-on].freeze

      def check
        @declared = Set.new(doc["extensions"].map { |use| use["name"] })

        uses +
          index.models.flat_map { |model| in_model(model) } +
          each(doc["views"], ["views"]) { |view, at| facets(view["ext"], at) + extension_view(view, at) }
      end

      private

      # The model, or the model before a change.
      def in_model(model)
        kinds(model, "entities", CORE_ENTITY_KINDS) +
          kinds(model, "relationships", CORE_RELATIONSHIP_KINDS) +
          %w[dataTypes useCases].flat_map do |key|
            each(model.model[key], model.at + [key]) { |element, at| facets(element["ext"], at) }
          end
      end

      # The kinds and the data of entities or relationships.
      def kinds(model, key, core)
        each(model.model[key], model.at + [key]) do |element, at|
          kind(element["kind"], core, at + ["kind"]) + facets(element["ext"], at)
        end
      end

      def uses
        each(doc["extensions"], ["extensions"]) do |use, at|
          if use["required"]
            [error(at, %(This document requires the "#{use["name"]}" extension, which this reader does not know))]
          else
            [Issue.warning(Issue.path(at),
                           %(Extension "#{use["name"]}" is not known here; its data is kept but not checked))]
          end
        end
      end

      def kind(kind, core, path)
        return [] if core.include?(kind)
        return [error(path, %(Unknown kind "#{kind}"))] unless kind.include?("/")

        namespace = kind.split("/", 2).first
        if @declared.include?(namespace)
          []
        else
          [error(path,
                 %(Kind "#{kind}" uses the undeclared extension "#{namespace}"))]
        end
      end

      def facets(ext, path)
        ext.keys.sort.reject { |namespace| @declared.include?(namespace) }.map do |namespace|
          error(path + ["ext", namespace], %(Data for the undeclared extension "#{namespace}"))
        end
      end

      def extension_view(view, path)
        return [] unless view["type"] == "extension"

        namespace = view["extension"].split("/", 2).first
        return [] if @declared.include?(namespace)

        [error(path + ["extension"], %(View uses the undeclared extension "#{namespace}"))]
      end
    end
  end
end
