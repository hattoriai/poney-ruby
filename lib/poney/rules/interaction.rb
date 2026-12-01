# frozen_string_literal: true

module Poney
  module Rules
    # R7: an interaction's participants exist, its step ids are unique,
    # fragments included, and messages go between its participants.
    class Interaction < Behavior
      def check
        participants = behavior["participants"]
        @participants = Set.new(participants)
        @listed = participants.join(", ")
        issues, _ids = steps(behavior["steps"], path + ["steps"], Set.new)

        each(participants, path + ["participants"]) { |id, at| entity(id, at) } + issues
      end

      private

      # Steps in order, fragments within. Returns [issues, ids].
      def steps(list, at, ids)
        issues = []

        list.each_with_index do |step, j|
          step_at = at + [j]
          issues << error(step_at + ["id"], %(Duplicate step id "#{step["id"]}")) if ids.include?(step["id"])

          found, ids = step_rules(step, step_at, ids | [step["id"]])
          issues.concat(found)
        end

        [issues, ids]
      end

      def step_rules(step, at, ids)
        return [message(step, at), ids] if step["type"] == "message"

        issues = []
        step["branches"].each_with_index do |branch, k|
          found, ids = steps(branch["steps"], at + ["branches", k, "steps"], ids)
          issues.concat(found)
        end
        [issues, ids]
      end

      def message(message, at)
        [["from", "send from"], ["to", "send to"]].filter_map do |side, verb|
          id = message[side]
          next if @participants.include?(id)

          error(at + [side], %("#{id}" is not a participant),
                %(Add "#{id}" to participants, or #{verb} one of: #{@listed}.))
        end +
          relationship(message["relationship"], at + ["relationship"]) +
          each(message["data"], at + ["data"]) { |id, data_at| data_type(id, data_at) }
      end
    end
  end
end
