# frozen_string_literal: true

require "json"
require "zeitwerk"

loader = Zeitwerk::Loader.for_gem
loader.setup

# The Poney format in Ruby: read, check and write Poney documents, as the
# {https://github.com/hattoriai/poney/blob/main/spec/SPEC.md specification}
# says.
#
# A Poney document (+.poney+, JSON) describes software, its views and its
# walkthroughs: stories that explain one change, tours of code as it is, or
# designs for code that does not exist yet.
# This library is a conforming reader and writer (§2). It draws nothing;
# the drawings are Poney's JavaScript packages.
#
#   doc = Poney.read(File.read("change.poney"))
#
#   doc.walkthroughs.each do |walkthrough|
#     walkthrough.scenes.each { |scene| puts "#{scene.title}: #{scene.text}" }
#   end
#
# Reading a document takes these steps, each from the specification:
#
# 1. A document written for an earlier version of the format is upgraded
#    (§11): versions 0.1.0 to 0.4.0 open as they are.
# 2. Its shape must match the format's published JSON Schema (§9.1). A
#    member that the format does not know is an error.
# 3. Code is a diff or an excerpt, not both.
# 4. The canonical form: every default filled in, and views written inside
#    walkthrough scenes moved into +views+ (§5.8).
# 5. The rules that JSON Schema cannot say (§9.2): unique identifiers,
#    references that exist, well-formed behaviors and walkthroughs, for the
#    model and for the model before each change. A required extension that
#    this reader does not know is an error; an optional one is kept, with a
#    warning (§8.4).
#
# Every problem is a {Poney::Issue}, with the path of the value, such as
# <tt>"model.relationships.4.target"</tt>, and often a hint.
module Poney
  class << self
    # Reads a document: JSON text, or JSON already decoded (a Hash; symbol
    # keys are read as strings).
    #
    # Returns the document in its canonical form, as records. Raises
    # {Poney::InvalidDocumentError}, with every issue, when there is at
    # least one error. Warnings alone do not stop a document; {check} lists
    # them.
    #
    # @return [Poney::Document]
    # @raise [Poney::InvalidDocumentError]
    def read(input)
      Document.from_json(canonical(input))
    end

    # True when {read} accepts the document.
    def valid?(input)
      check(input).none?(&:error?)
    end

    # Every issue of a document, errors and warnings, as an author or an
    # agent needs them to fix it. An empty array means a valid document with
    # nothing to report.
    #
    # @return [Array<Poney::Issue>]
    def check(input)
      run(input)[1]
    end

    # The canonical form of a document, as JSON (hashes with string keys):
    # what {read} turns into records. Use it to store or send a document
    # that other readers will read.
    #
    # @return [Hash]
    # @raise [Poney::InvalidDocumentError]
    def canonical(input)
      canonical, issues = run(input)
      raise InvalidDocumentError, issues if canonical.nil? || issues.any?(&:error?)

      canonical
    end

    # Writes a document as +.poney+ text: JSON indented by two spaces,
    # members in the format's order, and a final newline.
    #
    # The document is checked first, as {read} checks one: a writer gives
    # only documents a reader accepts (§2). Reading a document and writing
    # it keeps everything in it, data of unknown extensions too.
    #
    #   doc = Poney.read(File.read("change.poney"))
    #   File.write("change.poney", Poney.write(doc.with(project: doc.project.with(name: "Kestrel"))))
    #
    # @return [String]
    # @raise [Poney::InvalidDocumentError]
    def write(document)
      raise ArgumentError, "expected a Poney::Document, got #{document.class}" unless document.is_a?(Document)

      canonical(Writer.to_json(document))
      Writer.to_text(document)
    end

    # A document as JSON (hashes with string keys), without checking it.
    # @return [Hash]
    def to_h(document)
      Writer.to_json(document)
    end

    # The version of the format this library reads and writes, such as
    # <tt>"0.5.0"</tt>.
    def format_version = Schema.version

    private

    # The steps of reading, in order. Shape errors stop it: the rules need a
    # document of the right shape. Returns [canonical or nil, issues].
    def run(input)
      json, issue = decode(input)
      return [nil, [issue]] if issue

      shaped, issues = Schema.check(Upgrade.upgrade(json))
      return [nil, issues] unless issues.empty?

      shaped = Canonical.defaults(shaped)
      issues = Canonical.check_code(shaped)
      return [nil, issues] unless issues.empty?

      canonical = Canonical.canonical(shaped)
      [canonical, Rules.check(canonical)]
    end

    def decode(input)
      case input
      when String
        [JSON.parse(input), nil]
      when Hash
        # A copy in plain JSON: string keys, and nothing shared with the caller.
        [JSON.parse(JSON.generate(input)), nil]
      else
        raise ArgumentError, "expected JSON text or a Hash, got #{input.class}"
      end
    rescue JSON::ParserError => e
      [nil, Issue.error("", "The document is not JSON: #{e.message}")]
    end
  end
end
