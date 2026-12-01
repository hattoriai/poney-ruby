# frozen_string_literal: true

module Poney
  # How things look (§7), apart from what they mean: a style for each entity
  # kind and relationship kind, and overrides by element and by view.
  Presentation = Record.define(
    kinds: [:map, "Poney::Presentation::KindStyle"],
    relationships: [:map, "Poney::Presentation::LineStyle"],
    elements: [:map, "Poney::Presentation::Override"],
    views: [:map, [:map, "Poney::Presentation::Override"]]
  )

  class Presentation
    # The style of an entity kind: a shape, a tone, a Lucide icon name and a label.
    KindStyle = Record.define(
      shape: :value,
      tone: :value,
      icon: :value,
      label: :value
    )

    # The style of a relationship kind: a pattern and the marker at its target end.
    LineStyle = Record.define(
      pattern: :value,
      head: :value
    )

    # A style override for one element. +badge+ is a short tag drawn in the
    # corner of a box, such as "frozen"; +line+ (+"solid"+, +"dashed"+,
    # +"dotted"+) is the pattern of one relationship's line.
    Override = Record.define(
      tone: :value,
      icon: :value,
      width: :value,
      height: :value,
      emphasis: :value,
      badge: :value,
      line: :value
    )
  end
end
