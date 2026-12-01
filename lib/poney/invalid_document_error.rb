# frozen_string_literal: true

module Poney
  # Raised by {Poney.read}, {Poney.canonical} and {Poney.write} when a
  # document has errors. {#issues} lists them all, warnings too.
  class InvalidDocumentError < StandardError
    # @return [Array<Poney::Issue>]
    attr_reader :issues

    def initialize(issues)
      @issues = issues
      errors = issues.select(&:error?)
      more = errors.size > 1 ? " (and #{errors.size - 1} more)" : ""
      super("Invalid Poney document: #{errors.first}#{more}")
    end

    # The errors only.
    # @return [Array<Poney::Issue>]
    def errors = issues.select(&:error?)
  end
end
