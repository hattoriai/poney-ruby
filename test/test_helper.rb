# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "poney"
require "json_schemer"
require "minitest/autorun"

# The files that `rake poney:spec` copies from a release of Poney.
module Fixtures
  ROOT = File.expand_path(__dir__)

  module_function

  def json(path) = JSON.parse(File.read(path))

  def example(name) = json("#{ROOT}/fixtures/examples/#{name}.poney")

  def conformance_cases = json("#{ROOT}/conformance/manifest.json")["cases"]

  def conformance(file) = json("#{ROOT}/conformance/#{file}")

  def minimal = conformance("valid/minimal.poney")

  # The published JSON Schema, read by a full validator: the reference that
  # Poney::Schema must agree with.
  def schemer
    @schemer ||= JSONSchemer.schema(Poney::Schema.schema)
  end
end

module Minitest
  class Test
    def errors(input) = Poney.check(input).select(&:error?)

    def deep_copy(value) = JSON.parse(JSON.generate(value))
  end
end
