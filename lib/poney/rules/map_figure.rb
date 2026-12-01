# frozen_string_literal: true

module Poney
  module Rules
    # R18: a map's lanes, frames and details name entities of the map; an
    # entity is in one lane at most; a frame's entities share a lane; steps
    # are relationships.
    class MapFigure < Base
      def initialize(index, view, shown, path)
        super(index)
        @view = view
        @shown = shown
        @path = path
      end

      def check
        @lane_of = {}
        lanes + duplicate_ids + frames +
          each(@view["steps"], @path + ["steps"]) { |id, at| relationship(id, at) } +
          details
      end

      private

      def lanes
        @view["lanes"].each_with_index.flat_map do |lane, j|
          lane["members"].each_with_index.filter_map do |member, k|
            lane_member(lane, member, @path + ["lanes", j, "members", k])
          end
        end
      end

      def lane_member(lane, member, at)
        if !@shown.include?(member)
          error(at, %("#{member}" is not in this view))
        elsif @lane_of.key?(member)
          error(at, %("#{member}" is already in lane "#{@lane_of[member]}"), "Put each entity in one lane.")
        else
          @lane_of[member] = lane["id"]
          nil
        end
      end

      def duplicate_ids
        ids = ids_at(@view["lanes"], @path + ["lanes"]) + ids_at(@view["groups"], @path + ["groups"])
        repeated(ids) { |id| %(Duplicate lane or group id "#{id}") }
      end

      def frames
        each(@view["groups"], @path + ["groups"]) { |group, at| listed(group, at) + one_lane(group, at) }
      end

      # Entities of a frame that the view shows.
      def listed(group, at)
        group["members"].each_with_index.filter_map do |member, k|
          error(at + ["members", k], %("#{member}" is not in this view)) unless @shown.include?(member)
        end
      end

      def one_lane(group, at)
        return [] if @view["lanes"].empty?
        return [] unless group["members"].map { |member| @lane_of.fetch(member, "") }.uniq.size > 1

        [error(at + ["members"], %(The entities of group "#{group["id"]}" are in more than one lane),
               "Put the entities of one group in one lane, or make two groups.")]
      end

      def details
        @view["details"].keys.sort.reject { |id| @shown.include?(id) }.map do |id|
          error(@path + ["details", id], %("#{id}" is not in this view))
        end
      end
    end
  end
end
