# frozen_string_literal: true

module Poney
  # A view (§6): which part of the model one diagram shows, and how it is
  # organized. Each type has its own record; +type+ holds the format's name
  # for it.
  #
  # Every view also has +scope+ (the entity whose inside it shows, as C4
  # names it), +notes+ (short paragraphs under the diagram) and +legend+
  # (what each colour means, as +Poney::View::LegendEntry+).
  #
  # | +type+           | Record                     |
  # |------------------|----------------------------|
  # | +"architecture"+ | +Poney::View::Architecture+  |
  # | +"map"+          | +Poney::View::Map+           |
  # | +"sequence"+     | +Poney::View::Sequence+      |
  # | +"dataflow"+     | +Poney::View::DataFlow+      |
  # | +"activity"+     | +Poney::View::Activity+      |
  # | +"erd"+          | +Poney::View::Erd+           |
  # | +"state"+        | +Poney::View::State+         |
  # | +"usecase"+      | +Poney::View::UseCase+       |
  # | +"dependency"+   | +Poney::View::Dependency+    |
  # | +"class"+        | +Poney::View::Class+         |
  # | +"timeline"+     | +Poney::View::Timeline+      |
  # | +"deployment"+   | +Poney::View::Deployment+    |
  # | +"extension"+    | +Poney::View::Extension+     |
  module View
    # An activity diagram of one activity.
    Activity = Record.define(
      id: :value,
      type: :value,
      title: :value,
      description: :value,
      category: :value,
      positions: :value,
      scope: :value,
      notes: :value,
      legend: [:list, "Poney::View::LegendEntry"],
      ext: :value,
      activity: :value,
      swimlanes: :value
    )

    # An architecture view (§6): entities, the relationships between them, groups, and containers drawn closed.
    Architecture = Record.define(
      id: :value,
      type: :value,
      title: :value,
      description: :value,
      category: :value,
      positions: :value,
      scope: :value,
      notes: :value,
      legend: [:list, "Poney::View::LegendEntry"],
      ext: :value,
      entities: :value,
      relationships: :value,
      groups: [:list, "Poney::View::Group"],
      collapsed: :value,
      layout: :value
    )

    # A UML class diagram (§6): classes, interfaces and enumerations, with the
    # relationships between them. With +show_members+ false, each class is
    # drawn as a name. +members+ chooses, by class id, the attributes,
    # operations and literals to draw; a class not listed draws all of them.
    Class = Record.define(
      id: :value,
      type: :value,
      title: :value,
      description: :value,
      category: :value,
      positions: :value,
      scope: :value,
      notes: :value,
      legend: [:list, "Poney::View::LegendEntry"],
      ext: :value,
      entities: :value,
      relationships: :value,
      show_members: :value,
      members: :value
    )

    # A data flow diagram of some data flows.
    DataFlow = Record.define(
      id: :value,
      type: :value,
      title: :value,
      description: :value,
      category: :value,
      positions: :value,
      scope: :value,
      notes: :value,
      legend: [:list, "Poney::View::LegendEntry"],
      ext: :value,
      flows: :value,
      show_control_flow: :value
    )

    # A dependency diagram: entities in layers, top to bottom.
    Dependency = Record.define(
      id: :value,
      type: :value,
      title: :value,
      description: :value,
      category: :value,
      positions: :value,
      scope: :value,
      notes: :value,
      legend: [:list, "Poney::View::LegendEntry"],
      ext: :value,
      entities: :value,
      relationships: :value,
      layers: [:list, "Poney::View::Group"]
    )

    # A deployment diagram (§6): where software runs. +nodes+ are deployment
    # nodes, each drawn as a frame inside its parent node. Each entity is
    # drawn inside the node it is +deployed-on+. Without +entities+, the
    # view shows everything deployed on a shown node; without
    # +relationships+, every relationship between shown entities.
    Deployment = Record.define(
      id: :value,
      type: :value,
      title: :value,
      description: :value,
      category: :value,
      positions: :value,
      scope: :value,
      notes: :value,
      legend: [:list, "Poney::View::LegendEntry"],
      ext: :value,
      nodes: :value,
      entities: :value,
      relationships: :value,
      collapsed: :value,
      layout: :value
    )

    # An entity relationship diagram of some data types.
    Erd = Record.define(
      id: :value,
      type: :value,
      title: :value,
      description: :value,
      category: :value,
      positions: :value,
      scope: :value,
      notes: :value,
      legend: [:list, "Poney::View::LegendEntry"],
      ext: :value,
      data_types: :value,
      group_by_store: :value,
      field_limit: :value
    )

    # A view whose type an extension defines (§8.3): +extension+ names it as
    # +"<extension>/<view type>"+, and +data+ is the extension's.
    Extension = Record.define(
      id: :value,
      type: :value,
      title: :value,
      description: :value,
      category: :value,
      positions: :value,
      scope: :value,
      notes: :value,
      legend: [:list, "Poney::View::LegendEntry"],
      ext: :value,
      extension: :value,
      entities: :value,
      data: :value
    )

    # A group of entities in a view: a zone in an architecture view, a layer
    # in a dependency view, a frame with a title around entities in a map.
    Group = Record.define(
      id: :value,
      label: :value,
      description: :value,
      members: :value
    )

    # A lane of a map: a column (a row when the map goes down) with a heading.
    # +description+ is a short line above +label+. +boundary+, when present,
    # is the text of a dashed line drawn after the lane, such as "the network".
    Lane = Record.define(
      id: :value,
      label: :value,
      description: :value,
      members: :value,
      boundary: :value
    )

    # One line of a view's legend: what a colour (+tone+, as in §7) means in this view.
    LegendEntry = Record.define(
      tone: :value,
      label: :value
    )

    # A map (§6): a small, composed picture of how a dozen entities connect,
    # for one explanation. Walkthrough scenes use it most.
    #
    # +lanes+, +groups+, +steps+ and +details+ make it read like a figure in a
    # document: entities in columns with headings, frames with titles, numbered
    # lines, and short lines of text in a box. +layout+ has +"direction"+
    # (+"right"+ or +"down"+) and +"lines"+ (+"curved"+ or +"orthogonal"+).
    Map = Record.define(
      id: :value,
      type: :value,
      title: :value,
      description: :value,
      category: :value,
      positions: :value,
      scope: :value,
      notes: :value,
      legend: [:list, "Poney::View::LegendEntry"],
      ext: :value,
      entities: :value,
      relationships: :value,
      pass_through: :value,
      collapsed: :value,
      lanes: [:list, "Poney::View::Lane"],
      groups: [:list, "Poney::View::Group"],
      steps: :value,
      details: :value,
      layout: :value
    )

    # A sequence diagram of one interaction.
    Sequence = Record.define(
      id: :value,
      type: :value,
      title: :value,
      description: :value,
      category: :value,
      positions: :value,
      scope: :value,
      notes: :value,
      legend: [:list, "Poney::View::LegendEntry"],
      ext: :value,
      interaction: :value
    )

    # A state diagram of one state machine.
    State = Record.define(
      id: :value,
      type: :value,
      title: :value,
      description: :value,
      category: :value,
      positions: :value,
      scope: :value,
      notes: :value,
      legend: [:list, "Poney::View::LegendEntry"],
      ext: :value,
      state_machine: :value
    )

    # A Gantt chart or a trace of one timeline behavior: one row for each item,
    # indented under its parent. +axis+ is an optional text at the end of the
    # axis, such as "time, from the records".
    Timeline = Record.define(
      id: :value,
      type: :value,
      title: :value,
      description: :value,
      category: :value,
      positions: :value,
      scope: :value,
      notes: :value,
      legend: [:list, "Poney::View::LegendEntry"],
      ext: :value,
      timeline: :value,
      axis: :value
    )

    # A use case diagram.
    UseCase = Record.define(
      id: :value,
      type: :value,
      title: :value,
      description: :value,
      category: :value,
      positions: :value,
      scope: :value,
      notes: :value,
      legend: [:list, "Poney::View::LegendEntry"],
      ext: :value,
      use_cases: :value
    )

    TYPES = {
      "architecture" => "Poney::View::Architecture",
      "map" => "Poney::View::Map",
      "sequence" => "Poney::View::Sequence",
      "dataflow" => "Poney::View::DataFlow",
      "activity" => "Poney::View::Activity",
      "erd" => "Poney::View::Erd",
      "state" => "Poney::View::State",
      "usecase" => "Poney::View::UseCase",
      "dependency" => "Poney::View::Dependency",
      "class" => "Poney::View::Class",
      "timeline" => "Poney::View::Timeline",
      "deployment" => "Poney::View::Deployment",
      "extension" => "Poney::View::Extension"
    }.freeze

    # @api private
    def self.from_json(json) = Record.resolve(TYPES.fetch(json["type"])).from_json(json)
  end
end
