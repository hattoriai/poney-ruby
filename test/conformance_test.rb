# frozen_string_literal: true

require "test_helper"

# The specification's conformance suite (spec/conformance): a conforming
# reader accepts every valid document, refuses every invalid one, and
# reports an error at each path the manifest lists.
class ConformanceTest < Minitest::Test
  Fixtures.conformance_cases.each do |c|
    verb = c["valid"] ? "accepts" : "refuses"

    define_method("test_#{verb} #{c["file"]} (#{c["rule"]})") do
      doc = Fixtures.conformance(c["file"])
      errors = errors(doc).map(&:path)

      if c["valid"]
        assert_equal [], errors
        assert_instance_of Poney::Document, Poney.read(doc)
      else
        assert_raises(Poney::InvalidDocumentError) { Poney.read(doc) }
        (c["errorPaths"] || []).each do |path|
          assert_includes errors, path, "no error at #{path}: #{errors.inspect}"
        end
      end

      # Shape faults (§4) and members the format does not define (§9.1)
      # fail the published schema too; every other case fits it.
      assert_equal !["§4", "§9.1"].include?(c["rule"]), Fixtures.schemer.valid?(doc)
    end
  end

  %w[kestrel-commerce kestrel-gift-cards tour walkthrough].each do |name|
    define_method("test_reads the published example #{name}") do
      doc = Fixtures.example(name)
      assert_instance_of Poney::Document, Poney.read(doc)
      assert_equal [], errors(doc)
    end
  end
end
