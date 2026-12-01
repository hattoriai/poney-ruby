# frozen_string_literal: true

module Poney
  # The semantic model (§5): what the software is, independent of any diagram.
  Model = Record.define(
    entities: [:list, "Poney::Model::Entity"],
    relationships: [:list, "Poney::Model::Relationship"],
    data_types: [:list, "Poney::Model::DataType"],
    data_relations: [:list, "Poney::Model::DataRelation"],
    data_flows: [:list, "Poney::Model::DataFlow"],
    behaviors: [:list, "Poney::Model::Behavior"],
    use_cases: [:list, "Poney::Model::UseCase"]
  )

  class Model
    # A behavior (§5.6), by its +"kind"+: an interaction (+Poney::Model::Interaction+),
    # an activity (+Poney::Model::Activity+), a state machine
    # (+Poney::Model::StateMachine+) or a timeline (+Poney::Model::Timeline+).
    module Behavior
      FORMS = {
        "interaction" => "Poney::Model::Interaction",
        "activity" => "Poney::Model::Activity",
        "state-machine" => "Poney::Model::StateMachine",
        "timeline" => "Poney::Model::Timeline"
      }.freeze

      # @api private
      def self.from_json(json) = Record.resolve(FORMS.fetch(json["kind"])).from_json(json)
    end

    # A step of an interaction, by its +"type"+: a message (+Poney::Model::Message+)
    # or a combined fragment (+Poney::Model::Fragment+).
    module Step
      FORMS = {
        "message" => "Poney::Model::Message",
        "fragment" => "Poney::Model::Fragment"
      }.freeze

      # @api private
      def self.from_json(json) = Record.resolve(FORMS.fetch(json["type"])).from_json(json)
    end

    # A UML activity (§5.6.2): actions, decisions and the flows between them.
    Activity = Record.define(
      kind: :value,
      id: :value,
      name: :value,
      summary: :value,
      description: :value,
      nodes: [:list, "Poney::Model::ActivityNode"],
      flows: [:list, "Poney::Model::ActivityFlow"]
    )

    # A flow between two nodes of an activity, with an optional guard.
    ActivityFlow = Record.define(
      id: :value,
      from: :value,
      to: :value,
      guard: :value
    )

    # A node of an activity. +performed_by+ is the entity that does it: its swimlane.
    ActivityNode = Record.define(
      id: :value,
      kind: :value,
      label: :value,
      description: :value,
      performed_by: :value,
      outcome: :value
    )

    # What a class, an interface or an enumeration holds (UML). +visibility+ is
    # +"public"+, +"protected"+, +"private"+ or +"package"+.
    Attribute = Record.define(
      name: :value,
      type: :value,
      visibility: :value,
      static: :value
    )

    # A branch of a fragment: its guard and its steps.
    Branch = Record.define(
      guard: :value,
      steps: [:list, "Poney::Model::Step"]
    )

    # Data moving from one entity to another (§5.5). +via+ is the relationship that carries it, when one does.
    DataFlow = Record.define(
      id: :value,
      source: :value,
      target: :value,
      data: :value,
      label: :value,
      description: :value,
      via: :value
    )

    # A relation between two data types (§5.4), with crow's foot ends such as
    # +"exactly-one"+. +logical+ relations cross a service boundary and have
    # no database constraint.
    DataRelation = Record.define(
      id: :value,
      from: :value,
      to: :value,
      from_cardinality: :value,
      to_cardinality: :value,
      label: :value,
      via: :value,
      logical: :value
    )

    # A table, record, event or document (§5.3), with its fields, its owner and where it is stored.
    DataType = Record.define(
      id: :value,
      kind: :value,
      name: :value,
      summary: :value,
      description: :value,
      fields: [:list, "Poney::Model::Field"],
      owned_by: :value,
      stored_in: :value,
      source_refs: [:list, "Poney::Model::SourceRef"],
      ext: :value
    )

    # A part of the software (§5.1): a person, a system, a service, a database…
    # +kind+ is a core kind such as +"service"+, or an extension's, such as
    # +"ownership/team"+. +parent+ names the entity it is inside, and
    # +repository+ the repository its code is in (default: its parent's).
    #
    # A +"class"+, an +"interface"+ or an +"enumeration"+ can list its
    # +attributes+ and +operations+ (UML); an enumeration its +literals+; a
    # class can be +abstract+.
    Entity = Record.define(
      id: :value,
      kind: :value,
      name: :value,
      summary: :value,
      description: :value,
      parent: :value,
      repository: :value,
      technology: :value,
      tags: :value,
      source_refs: [:list, "Poney::Model::SourceRef"],
      abstract: :value,
      attributes: [:list, "Poney::Model::Attribute"],
      operations: [:list, "Poney::Model::Operation"],
      literals: :value,
      metadata: :value,
      ext: :value
    )

    # A field of a data type (§5.3). +references+ is its foreign key, when it has one.
    Field = Record.define(
      name: :value,
      type: :value,
      description: :value,
      primary_key: :value,
      nullable: :value,
      unique: :value,
      references: "Poney::Model::ForeignKey"
    )

    # The data type and field a foreign key points at.
    ForeignKey = Record.define(
      data_type: :value,
      field: :value
    )

    # A combined fragment of an interaction (+"alt"+, +"opt"+, +"loop"+,
    # +"par"+, +"break"+ or +"critical"+), with its branches.
    Fragment = Record.define(
      type: :value,
      id: :value,
      kind: :value,
      label: :value,
      branches: [:list, "Poney::Model::Branch"]
    )

    # A UML interaction (§5.6.1): participants, left to right, and the messages between them, in order.
    Interaction = Record.define(
      kind: :value,
      id: :value,
      name: :value,
      summary: :value,
      description: :value,
      participants: :value,
      steps: [:list, "Poney::Model::Step"]
    )

    # A message of an interaction: +kind+ is +"call"+, +"return"+, +"async"+ or +"self"+.
    Message = Record.define(
      type: :value,
      id: :value,
      kind: :value,
      from: :value,
      to: :value,
      label: :value,
      description: :value,
      relationship: :value,
      data: :value
    )

    # How many objects are at each end of an association, an aggregation or a
    # composition (UML): +"1"+, +"0..1"+, +"*"+, +"1..*"+, +"2..5"+.
    Multiplicity = Record.define(
      source: :value,
      target: :value
    )

    # What a class, an interface or an enumeration does (UML). +parameters+ is
    # written as in a diagram, such as +"order: Order, amount: Money"+.
    Operation = Record.define(
      name: :value,
      parameters: :value,
      returns: :value,
      visibility: :value,
      static: :value,
      abstract: :value
    )

    # How one entity uses another (§5.2), such as +"calls"+ or +"publishes"+.
    # +data+ lists the data types that travel along it.
    #
    # An +"association"+, an +"aggregation"+ or a +"composition"+ can have a
    # +multiplicity+ at each end (UML).
    Relationship = Record.define(
      id: :value,
      kind: :value,
      source: :value,
      target: :value,
      label: :value,
      description: :value,
      protocol: :value,
      data: :value,
      multiplicity: "Poney::Model::Multiplicity",
      metadata: :value,
      ext: :value
    )

    # Where an element is in the code: a path in the repository, and optionally a line and a symbol.
    SourceRef = Record.define(
      path: :value,
      line: :value,
      symbol: :value,
      repository: :value
    )

    # A state of a state machine: +kind+ is +"initial"+, +"state"+, +"final"+
    # or +"choice"+ (UML's choice pseudostate). +parent+ names the composite
    # state it is inside.
    State = Record.define(
      id: :value,
      kind: :value,
      name: :value,
      description: :value,
      parent: :value,
      entry_actions: :value,
      exit_actions: :value,
      outcome: :value
    )

    # A state machine (§5.6.3): the lifecycle of +subject+, owned by +owner+.
    # +enumeration+ names an entity of kind +"enumeration"+ whose literals are
    # its states, when the code keeps the state in one.
    StateMachine = Record.define(
      kind: :value,
      id: :value,
      name: :value,
      summary: :value,
      description: :value,
      subject: :value,
      owner: :value,
      enumeration: :value,
      states: [:list, "Poney::Model::State"],
      transitions: [:list, "Poney::Model::Transition"]
    )

    # A timeline (§5.6.4): work over time. The tasks and milestones of a Gantt
    # chart, the spans of a trace, or the history of a part of the code, change
    # by change. +unit+ says what a time counts, such as +"ms"+. On a
    # +"linear"+ scale, distance along the axis is time; on an +"ordinal"+
    # scale, the distinct times are placed in order at equal steps. +ticks+
    # label the axis. Items form a tree through their +parent+.
    Timeline = Record.define(
      kind: :value,
      id: :value,
      name: :value,
      summary: :value,
      description: :value,
      unit: :value,
      scale: :value,
      ticks: [:list, "Poney::Model::TimelineTick"],
      items: [:list, "Poney::Model::TimelineItem"]
    )

    # A moment on a timeline item's row. +state+ (+"new"+, +"changed"+ or
    # +"removed"+) says what it did to the item. +walkthrough+ and +scene+
    # link it to the walkthrough, and the scene, that explain it.
    TimelineEvent = Record.define(
      at: :value,
      label: :value,
      state: :value,
      walkthrough: :value,
      scene: :value
    )

    # An item of a timeline: a task, a span or a part of the code. Without
    # +end+, it is a milestone, one point in time; an +ongoing+ item has not
    # ended. +parent+ is the item it is part of, +entity+ the entity that does
    # the work, and +events+ the moments on its row.
    TimelineItem = Record.define(
      id: :value,
      label: :value,
      start: :value,
      end: :value,
      ongoing: :value,
      events: [:list, "Poney::Model::TimelineEvent"],
      parent: :value,
      source: :value,
      entity: :value,
      milestone: :value,
      description: :value
    )

    # A label on a timeline's axis, such as a date, a version or a commit.
    TimelineTick = Record.define(
      at: :value,
      label: :value
    )

    # A transition between two states, on an event, with an optional guard and actions.
    Transition = Record.define(
      id: :value,
      from: :value,
      to: :value,
      event: :value,
      guard: :value,
      actions: :value,
      description: :value,
      triggered_by: :value
    )

    # A UML use case (§5.7): something an actor does with the system.
    UseCase = Record.define(
      id: :value,
      name: :value,
      summary: :value,
      area: :value,
      actors: :value,
      supporting: :value,
      realized_by: :value,
      behaviors: :value,
      includes: :value,
      ext: :value
    )
  end
end
