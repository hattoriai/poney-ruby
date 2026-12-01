# frozen_string_literal: true

module Poney
  module Rules
    # R16: repositories have unique ids, and everything that names one
    # names a listed one.
    class Repositories < Base
      def check
        listed = doc["project"]["repositories"]
        @ids = Set.new(listed.map { |repository| repository["id"] })
        duplicates = repeated(ids_at(listed, %w[project repositories])) { |id| %(Duplicate repository "#{id}") }

        duplicates + in_model + in_walkthroughs
      end

      private

      def in_model
        model = doc["model"]

        each(model["entities"], %w[model entities]) do |entity, at|
          named(entity, at) + each(entity["sourceRefs"], at + ["sourceRefs"]) { |ref, rat| named(ref, rat) }
        end +
          each(model["dataTypes"], %w[model dataTypes]) do |type, at|
            each(type["sourceRefs"], at + ["sourceRefs"]) { |ref, rat| named(ref, rat) }
          end
      end

      def in_walkthroughs
        each(doc["walkthroughs"], ["walkthroughs"]) do |walkthrough, at|
          each(walkthrough["scenes"], at + ["scenes"]) do |scene, sat|
            each(scene["code"], sat + ["code"]) { |code, cat| named(code, cat) } +
              each(scene["proof"], sat + ["proof"]) { |proof, pat| named(proof, pat) }
          end
        end
      end

      def named(item, path)
        id = item["repository"]
        path += ["repository"]

        if id.nil? || @ids.include?(id)
          []
        elsif @ids.empty?
          [error(path, %(Unknown repository "#{id}"),
                 'List the repositories in "project.repositories" as { "id", "url" }, and name one by its id.')]
        else
          [unknown(path, "repository", id, @ids, "repository to project.repositories")]
        end
      end
    end
  end
end
