# frozen_string_literal: true

module Poney
  # A scene of a walkthrough: the point of it in plain words (+text+), the
  # view it shows (+view+, an id; +nil+ for a scene of code only), what to
  # keep bright (+focus+), numbered notes on elements (+callouts+), the code,
  # the proof, a path to play (+trace+), and emphasis by meaning (+effects+,
  # +badges+). Refs are text, such as +"entity:order-service"+; see
  # +Poney::Ref+.
  Scene = Record.define(
    id: :value,
    title: :value,
    text: :value,
    risk: :value,
    view: :value,
    focus: :value,
    callouts: [:list, "Poney::Scene::Callout"],
    cases: [:list, "Poney::Scene::Case"],
    proof: [:list, "Poney::Scene::Proof"],
    question: :value,
    questions: :value,
    code: [:list, "Poney::Scene::CodeBlock"],
    trace: [:list, "Poney::Scene::TraceStep"],
    effects: [:list, "Poney::Scene::Effect"],
    badges: [:list, "Poney::Scene::Badge"]
  )

  class Scene
    # A short fact pinned on an element: a count, a latency, a size.
    Badge = Record.define(
      target: :value,
      text: :value,
      tone: :value
    )

    # A numbered note on an element, in reading order.
    Callout = Record.define(
      target: :value,
      text: :value
    )

    # What the code does in one case.
    Case = Record.define(
      when: :value,
      then: :value,
      note: :value
    )

    # Code to read, as diff hunks. An excerpt of a file as it is becomes one
    # hunk of unchanged (+"ctx"+) lines. +notes+ sit under a line, by its new
    # line number.
    CodeBlock = Record.define(
      path: :value,
      repository: :value,
      title: :value,
      hunks: [:list, "Poney::Scene::Hunk"],
      notes: [:list, "Poney::Scene::Note"]
    )

    # A line of a diff: +kind+ is +"add"+, +"del"+ or +"ctx"+; +old+ and +new+ are its line numbers on each side.
    DiffLine = Record.define(
      kind: :value,
      old: :value,
      new: :value,
      text: :value
    )

    # What a reader must see on an element, by meaning: +"flow"+,
    # +"attention"+, +"hot-path"+, +"slow"+, +"failing"+ or +"blocked"+.
    Effect = Record.define(
      target: :value,
      as: :value,
      tone: :value
    )

    # A hunk of a diff.
    Hunk = Record.define(
      header: :value,
      lines: [:list, "Poney::Scene::DiffLine"]
    )

    # A note under a line of code.
    Note = Record.define(
      line: :value,
      text: :value
    )

    # Evidence: a test, a check, a run. +missing+ marks proof that does not exist yet.
    Proof = Record.define(
      text: :value,
      source: :value,
      test: :value,
      repository: :value,
      missing: :value
    )

    # One step of a path the reader can play: a line, a message, a transition, or a box to stop at.
    TraceStep = Record.define(
      ref: :value,
      caption: :value
    )
  end
end
