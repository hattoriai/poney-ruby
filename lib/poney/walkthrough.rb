# frozen_string_literal: true

module Poney
  # A walkthrough (§5.8): a story that explains one change (+kind: "change"+),
  # a tour of code as it is (+kind: "tour"+), or a design for code that does
  # not exist yet (+kind: "design"+). Its scenes come in reading order.
  # +marks+ say what the change adds, changes or removes; +removed+ holds the
  # elements the change removes, to draw them as they were. +options+ are what
  # a design considered and did not choose.
  Walkthrough = Record.define(
    id: :value,
    kind: :value,
    title: :value,
    summary: :value,
    source: "Poney::Walkthrough::Source",
    story: "Poney::Walkthrough::Story",
    overview: :value,
    verdict: "Poney::Walkthrough::Verdict",
    marks: [:list, "Poney::Walkthrough::Mark"],
    options: [:list, "Poney::Walkthrough::Option"],
    removed: "Poney::Walkthrough::Removed",
    scenes: [:list, "Poney::Scene"]
  )

  class Walkthrough
    # A fact of a verdict: a label and a value.
    Fact = Record.define(
      label: :value,
      value: :value
    )

    # What a reviewer found: a +"risk"+ to weigh or a +"note"+. +scene+ is where it shows.
    Finding = Record.define(
      text: :value,
      severity: :value,
      scene: :value
    )

    # A mark: the element +ref+ is +"new"+, +"changed"+ or +"removed"+ in the change.
    Mark = Record.define(
      ref: :value,
      state: :value,
      note: :value
    )

    # An option that a design considered and did not choose, and why. +view+ is the id of a view that shows it.
    Option = Record.define(
      title: :value,
      text: :value,
      view: :value
    )

    # The elements a change removes, as they were.
    Removed = Record.define(
      entities: [:list, "Poney::Model::Entity"],
      relationships: [:list, "Poney::Model::Relationship"],
      transitions: [:list, "Poney::Walkthrough::RemovedTransition"]
    )

    # A transition a change removes, with its state machine.
    RemovedTransition = Record.define(
      state_machine: :value,
      transition: "Poney::Model::Transition"
    )

    # Where a walkthrough comes from: a merge request, a commit, a repository, a request.
    # +design+ is the design that a change builds: the id of a walkthrough, or "<file>#<id>".
    Source = Record.define(
      kind: :value,
      ref: :value,
      head: :value,
      url: :value,
      repository: :value,
      base: :value,
      design: :value,
      author: :value,
      files: :value,
      added: :value,
      removed: :value
    )

    # What changes for a person (a change or a design, with +before+ and +after+), or what the code is for (a tour).
    Story = Record.define(
      text: :value,
      before: :value,
      after: :value
    )

    # The reviewer's verdict: a risk (+"look"+ or +"routine"+), facts, and findings.
    Verdict = Record.define(
      risk: :value,
      facts: [:list, "Poney::Walkthrough::Fact"],
      findings: [:list, "Poney::Walkthrough::Finding"]
    )
  end
end
