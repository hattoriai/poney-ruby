# frozen_string_literal: true

module Poney
  # @api private
  #
  # The rules JSON Schema cannot say (§9.2, §8.4), on a canonical document:
  # identifiers are unique, every reference names something that exists,
  # behaviors are well formed, walkthroughs point at real elements, and
  # extensions are declared. Errors make the document invalid; W1 and
  # unknown optional extensions are warnings.
  #
  # Each class checks one part of the document. They run in this order,
  # which is the order of the issues: the order of Poney's reference reader.
  module Rules
    ALL = [
      Unique,        # R1
      Entities,      # R2, R15, R19
      Relationships, # R3, R15, R19
      Repositories,  # R16
      DataModel,     # R4–R6
      Behaviors,     # R7–R9, R17
      UseCases,      # R10
      Views,         # R11, R18, R19
      Walkthroughs,  # R13, R14
      DefaultView,   # R12
      Styles,        # W1
      Extensions     # §8.4
    ].freeze

    def self.check(doc)
      index = Index.new(doc)
      ALL.flat_map { |rules| rules.new(index).check }
    end

    # Up to three candidates close to +value+, the closest first.
    def self.suggest(value, candidates)
      length = value.grapheme_clusters.size
      scored = candidates.filter_map do |candidate|
        cost = distance(value, candidate)
        close = cost <= [2, [length, candidate.grapheme_clusters.size].max / 3].max
        [cost, candidate] if close || candidate.include?(value) || value.include?(candidate)
      end
      return [] if scored.empty?

      sorted = scored.sort
      best = sorted.first.first
      sorted.select { |cost, _| cost <= best + 1 }.first(3).map(&:last)
    end

    # Levenshtein distance, one row at a time.
    def self.distance(left, right)
      right = right.grapheme_clusters
      above = (0..right.size).to_a
      left.grapheme_clusters.each_with_index do |ca, i|
        row = [i + 1]
        right.each_with_index do |cb, j|
          cost = ca == cb ? 0 : 1
          row << [above[j + 1] + 1, row[j] + 1, above[j] + cost].min
        end
        above = row
      end
      above.last
    end
  end
end
