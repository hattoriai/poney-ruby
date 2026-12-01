# frozen_string_literal: true

module Poney
  # An extension a document uses (§8.1). A reader that does not know a required one refuses the document.
  ExtensionUse = Record.define(
    name: :value,
    version: :value,
    required: :value
  )
end
