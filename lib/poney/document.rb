# frozen_string_literal: true

module Poney
  # A Poney document in its canonical form (§3): one model of a system, its
  # views, its walkthroughs and its presentation. Every default is filled in,
  # and views written inside walkthrough scenes are in +views+, so a scene's
  # +view+ is always the id of one.
  Document = Record.define(
    poney_version: :value,
    project: "Poney::Project",
    extensions: [:list, "Poney::ExtensionUse"],
    model: "Poney::Model",
    views: [:list, "Poney::View"],
    walkthroughs: [:list, "Poney::Walkthrough"],
    presentation: "Poney::Presentation"
  )
end
