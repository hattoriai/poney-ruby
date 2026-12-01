# frozen_string_literal: true

module Poney
  # One problem in a document.
  #
  # An error makes the document invalid; a warning is information for the
  # author. +path+ names the value, as the specification writes it (§9.4):
  # member names and array indexes joined by dots, from the root, for
  # example <tt>"model.relationships.4.target"</tt>. +hint+ says how to fix
  # it, when the reader can tell.
  Issue = Data.define(:path, :message, :severity, :hint) do
    def initialize(path:, message:, severity:, hint: nil)
      super
    end

    # @api private
    def self.error(path, message, hint = nil)
      new(path: path, message: message, severity: :error, hint: hint)
    end

    # @api private
    def self.warning(path, message, hint = nil)
      new(path: path, message: message, severity: :warning, hint: hint)
    end

    # @api private
    # Segments joined by dots: <tt>["model", "entities", 3, "id"]</tt> is
    # <tt>"model.entities.3.id"</tt>.
    def self.path(segments)
      segments.join(".")
    end

    def error? = severity == :error
    def warning? = severity == :warning

    def to_s
      path.empty? ? message : "#{path}: #{message}"
    end
  end
end
