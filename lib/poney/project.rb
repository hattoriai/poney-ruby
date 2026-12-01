# frozen_string_literal: true

module Poney
  # What a document describes (§3.2). +default_view+ is the id of the view to open first.
  #
  # +repository+ is where the document's own code is. A system's code can be
  # in several repositories: +repositories+ lists them, and entities, source
  # references, code blocks and proof name one by its id.
  Project = Record.define(
    id: :value,
    name: :value,
    description: :value,
    repository: :value,
    repositories: [:list, "Poney::Project::Repository"],
    default_view: :value
  )

  class Project
    # A repository the system's code is in (§3.2): +id+ names it in the
    # +repository+ member of entities, source references, code blocks and
    # proof; +url+ is its address, such as a Git URL.
    Repository = Record.define(
      id: :value,
      url: :value,
      description: :value
    )
  end
end
