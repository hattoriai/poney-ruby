# frozen_string_literal: true

module Poney
  module Rules
    # R20: a line that is in a walkthrough's "before" and in the model joins
    # the same two elements in both: a relationship, a data relation, a data
    # flow, an activity flow, a transition or a message. A line that now
    # joins other elements is a new line, with an id of its own.
    class SameEnds < Base
      HINT = "A line that now joins other elements is a new line: give it an id of its own, and keep the old one " \
             'only in "before".'
      LINES = { "relationships" => %w[source target], "dataRelations" => %w[from to],
                "dataFlows" => %w[source target] }.freeze

      # +before+ and +after+: the indexes of the two models.
      def initialize(before, after)
        super(before)
        @after = after.model
      end

      def check
        LINES.flat_map { |key, ends| lines(model[key], @after[key], ends, at + [key]) } +
          each(model["behaviors"], at + ["behaviors"]) { |behavior, path| in_behavior(behavior, path) }
      end

      private

      def lines(before, after, ends, path)
        later = after.to_h { |line| [line["id"], line] }

        each(before, path) do |line, at|
          now = later[line["id"]]
          next [] if now.nil?

          a, b = line.values_at(*ends)
          c, d = now.values_at(*ends)
          next [] if a == c && b == d

          [error(at, %("#{line["id"]}" joins "#{a}" to "#{b}" before the change, and "#{c}" to "#{d}" after it), HINT)]
        end
      end

      def in_behavior(behavior, path)
        now = @after["behaviors"].find { |other| other["id"] == behavior["id"] && other["kind"] == behavior["kind"] }
        return [] if now.nil?

        case behavior["kind"]
        when "activity" then lines(behavior["flows"], now["flows"], %w[from to], path + ["flows"])
        when "state-machine"
          lines(behavior["transitions"], now["transitions"], %w[from to], path + ["transitions"])
        when "interaction" then messages(behavior["steps"], now["steps"], path + ["steps"])
        else []
        end
      end

      # A message is reported at the steps of its interaction.
      def messages(before, after, path)
        later = index.messages(after).to_h { |message| [message["id"], message] }

        index.messages(before).filter_map do |message|
          now = later[message["id"]]
          next if now.nil? || (now["from"] == message["from"] && now["to"] == message["to"])

          error(path, %(The message "#{message["id"]}" goes from "#{message["from"]}" to "#{message["to"]}" ) +
                      %(before the change, and from "#{now["from"]}" to "#{now["to"]}" after it), HINT)
        end
      end
    end
  end
end
