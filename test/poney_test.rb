# frozen_string_literal: true

require "test_helper"

class ReadTest < Minitest::Test
  def test_takes_json_text_or_decoded_json
    doc = Poney.read(JSON.generate(Fixtures.minimal))
    assert_equal doc, Poney.read(Fixtures.minimal)
  end

  def test_takes_a_hash_with_symbol_keys
    symbols = JSON.parse(JSON.generate(Fixtures.minimal), symbolize_names: true)
    assert_equal Poney.read(Fixtures.minimal), Poney.read(symbols)
  end

  def test_does_not_change_the_hash_it_reads
    doc = Fixtures.minimal
    before = deep_copy(doc)
    Poney.read(doc)
    assert_equal before, doc
  end

  def test_refuses_text_that_is_not_json
    error = assert_raises(Poney::InvalidDocumentError) { Poney.read("{") }
    issue, = error.issues
    assert_equal "", issue.path
    assert_match(/\AThe document is not JSON/, issue.message)
  end

  def test_refuses_other_values
    assert_raises(ArgumentError) { Poney.read(3) }
  end

  def test_refuses_a_member_the_format_does_not_know_and_says_where
    doc = Fixtures.minimal
    doc["project"]["colour"] = "red"

    error = assert_raises(Poney::InvalidDocumentError) { Poney.read(doc) }
    assert_equal 1, error.issues.size
    issue = error.issues.first
    assert_equal "project.colour", issue.path
    assert_equal 'Unknown member "colour"', issue.message
    assert_match(/Remove/, issue.hint)
  end

  def test_names_the_field_at_fault_inside_a_union_not_the_union
    doc = Fixtures.minimal
    doc["views"][0]["title"] = 7
    assert_equal([["views.0.title", "Expected string, received number"]], errors(doc).map { |i| [i.path, i.message] })

    doc = Fixtures.minimal
    doc["views"][0]["type"] = "pie"
    issues = errors(doc)
    assert_equal ["views.0.type"], issues.map(&:path)
    assert_match(/\AUse one of: /, issues.first.hint)
  end

  def test_fills_in_the_defaults_the_canonical_form
    doc = Poney.read(Fixtures.minimal.except("presentation"))
    assert_equal [], doc.walkthroughs
    assert_equal "card", doc.presentation.kinds["service"].shape
    assert(doc.model.entities.all? { |e| e.tags == [] && e.ext == {} })
  end

  def test_raises_with_every_issue
    doc = Fixtures.minimal
    doc["project"]["id"] = "Not An Id"
    error = assert_raises(Poney::InvalidDocumentError) { Poney.read(doc) }
    assert_includes error.message, 'project.id: "Not An Id" is not an identifier'
  end

  def test_valid
    assert Poney.valid?(Fixtures.minimal)
    refute Poney.valid?("{")
  end

  def test_records_are_typed
    doc = Poney.read(Fixtures.example("kestrel-commerce"))
    assert_instance_of Poney::Document, doc
    assert_instance_of Poney::Project, doc.project
    assert_instance_of Poney::Model::Entity, doc.model.entities.first
    assert(doc.views.all? { |v| v.class.name.start_with?("Poney::View::") })
    assert(doc.model.behaviors.all? { |b| b.class.name.start_with?("Poney::Model::") })
  end
end

class WalkthroughTest < Minitest::Test
  def setup
    @doc = Poney.read(Fixtures.example("kestrel-commerce"))
  end

  def test_scenes_point_at_views_by_id_also_views_written_inside_them
    ids = @doc.views.map(&:id)

    @doc.walkthroughs.each do |w|
      w.scenes.each do |s|
        next unless s.view

        assert_kind_of String, s.view
        assert_includes ids, s.view
      end
    end
  end

  def test_an_excerpt_is_one_hunk_of_unchanged_lines_numbered_from_its_start
    doc = Fixtures.minimal
    doc["walkthroughs"] = [{
      "id" => "t", "kind" => "tour", "title" => "T", "summary" => "S", "story" => { "text" => "Why" },
      "scenes" => [{ "id" => "s", "title" => "S", "text" => "T",
                     "code" => [{ "path" => "a.rb", "start" => 10, "text" => "a\nb\n" }] }]
    }]

    code = Poney.read(doc).walkthroughs.first.scenes.first.code.first
    lines = code.hunks.map { |h| h.lines.map { |l| [l.kind, l.new, l.text] } }
    assert_equal [[["ctx", 10, "a"], ["ctx", 11, "b"]]], lines
  end

  def test_code_is_a_diff_or_an_excerpt_not_both
    doc = Fixtures.example("walkthrough")
    doc["walkthroughs"][0]["scenes"][0]["code"] = [{
      "path" => "a.rb", "start" => 1, "text" => "x",
      "hunks" => [{ "lines" => [{ "kind" => "ctx", "text" => "x" }] }]
    }]

    issues = errors(doc)
    assert_equal ["walkthroughs.0.scenes.0.code.0"], issues.map(&:path)
    assert issues.first.message.start_with?('Give "hunks"')
  end
end

class BeforeTest < Minitest::Test
  def setup
    @doc = Fixtures.example("kestrel-commerce")
  end

  def test_a_change_has_the_model_before_it
    walkthrough = Poney.read(@doc).walkthroughs.first

    assert_equal "change", walkthrough.kind
    assert_instance_of Poney::Model, walkthrough.before
    assert_includes walkthrough.before.entities.map(&:id), "order-db"
  end

  def test_requires_a_mark_to_agree_with_the_model_before_the_change
    @doc["walkthroughs"][0]["marks"].push(
      { "ref" => "entity:order-db", "state" => "new" },
      { "ref" => "entity:retry-worker", "state" => "changed" },
      { "ref" => "state:order-lifecycle:s-failed", "state" => "removed" }
    )
    issues = errors(@doc).to_h { |issue| [issue.path, issue.message] }

    assert_equal '"entity:order-db" is marked new but is in "before"', issues["walkthroughs.0.marks.3.state"]
    assert_equal '"entity:retry-worker" is marked changed but is not in "before"',
                 issues["walkthroughs.0.marks.4.state"]
    assert_equal '"state:order-lifecycle:s-failed" is marked removed but is in the model',
                 issues["walkthroughs.0.marks.5.state"]
  end

  def test_needs_the_model_before_a_change_and_checks_it_as_a_model
    before = @doc["walkthroughs"][0].delete("before")
    assert_includes errors(@doc).map { |issue| [issue.path, issue.message] },
                    ["walkthroughs.0.before", 'A change walkthrough needs "before"']

    line = { "id" => "r-x", "kind" => "calls", "source" => "nobody", "target" => "order-service", "label" => "x" }
    @doc["walkthroughs"][0]["before"] = before.merge("relationships" => before["relationships"] + [line])
    issue = errors(@doc).find do |i|
      i.path == "walkthroughs.0.before.relationships.#{before["relationships"].size}.source"
    end
    assert_equal 'Unknown entity "nobody"', issue.message
    assert_equal "Add a entity to walkthroughs.0.before.entities with this id, or use an existing one.", issue.hint
  end

  def test_a_tour_and_a_design_of_a_new_system_have_no_model_before
    @doc["walkthroughs"][1]["before"] = {}
    assert_equal([["walkthroughs.1.before", 'A tour has no "before"']],
                 errors(@doc).map { |issue| [issue.path, issue.message] })

    design = Fixtures.conformance("valid/design-new-system.poney")
    design["walkthroughs"][0]["before"] = {}
    assert_equal([["walkthroughs.0.before", 'A design of a new system has no "before"']],
                 errors(design).map { |issue| [issue.path, issue.message] })
  end

  def test_refuses_a_line_that_joins_other_elements_before_the_change_under_the_same_id
    lifecycle = @doc["walkthroughs"][0]["before"]["behaviors"].find { |b| b["id"] == "order-lifecycle" }
    lifecycle["transitions"] << { "id" => "t-declined", "from" => "s-awaiting", "to" => "s-cancelled",
                                  "event" => "Payment declined" }
    issue = errors(@doc).find { |i| i.message.start_with?('"t-declined" joins') }

    assert_equal '"t-declined" joins "s-awaiting" to "s-cancelled" before the change, and "s-awaiting" to "s-failed" ' \
                 "after it", issue.message
    assert_match(/\Awalkthroughs\.0\.before\.behaviors\.\d+\.transitions\.\d+\z/, issue.path)
  end

  def test_reports_a_message_that_moves_at_the_steps_of_its_interaction
    login = @doc["walkthroughs"][0]["before"]["behaviors"][0]
    login["steps"][0]["to"] = "api-gateway"

    assert_equal([["walkthroughs.0.before.behaviors.0.steps",
                   'The message "l1" goes from "customer" to "api-gateway" before the change, ' \
                   'and from "customer" to "storefront" after it']],
                 errors(@doc).map { |issue| [issue.path, issue.message] })
  end

  def test_a_view_names_elements_of_the_model_before_a_change
    before = @doc["walkthroughs"][0]["before"]
    before["entities"] << { "id" => "old-cache", "kind" => "cache", "name" => "Old cache", "summary" => "" }
    view = @doc["views"].find { |v| v["type"] == "architecture" }
    view["entities"] << "old-cache"

    assert_equal [], errors(@doc)
    @doc["walkthroughs"][0]["marks"] << { "ref" => "entity:old-cache", "state" => "removed" }
    assert_equal [], errors(@doc)
  end
end

class DesignTest < Minitest::Test
  def test_reads_a_design_with_the_options_it_did_not_choose
    doc = Poney.read(Fixtures.example("kestrel-gift-cards"))
    design = doc.walkthroughs.first

    assert_equal "design", design.kind
    refute_empty design.options
    assert(design.options.all? { |option| option.title && option.text })
  end
end

class VersionsTest < Minitest::Test
  def test_opens_a_010_document_with_the_current_names
    old = Fixtures.minimal.merge("poneyVersion" => "0.1.0")
    old["model"]["entities"][0]["kind"] = "module"

    doc = Poney.read(old)
    assert_equal "0.5.0", doc.poney_version
    assert_equal "component", doc.model.entities.first.kind
    assert_equal "0.5.0", Poney.format_version
  end

  def test_opens_a_020_or_030_document_by_changing_its_version_only
    %w[0.2.0 0.3.0].each do |version|
      doc = Poney.read(Fixtures.minimal.merge("poneyVersion" => version))
      assert_equal "0.5.0", doc.poney_version
      assert_equal Poney.read(Fixtures.minimal).with(poney_version: nil), doc.with(poney_version: nil)
    end
  end
end

# A 0.4.0 change: a new question in an activity, a removed cache on a map,
# and a flow marked changed that now ends at the new question.
class Upgrade040Test < Minitest::Test
  def change040
    {
      "poneyVersion" => "0.4.0",
      "project" => { "id" => "imports", "name" => "Imports", "description" => "" },
      "model" => {
        "entities" => [
          { "id" => "job", "kind" => "component", "name" => "Import job", "summary" => "" },
          { "id" => "dispatcher", "kind" => "component", "name" => "Dispatcher", "summary" => "" }
        ],
        "relationships" => [{ "id" => "r-job-disp", "kind" => "calls", "source" => "job", "target" => "dispatcher",
                              "label" => "Advances the chain" }],
        "behaviors" => [{
          "kind" => "activity", "id" => "run", "name" => "One attempt", "summary" => "",
          "nodes" => [
            { "id" => "start", "kind" => "initial", "label" => "Start", "performedBy" => "job" },
            { "id" => "ready", "kind" => "decision", "label" => "Import ready?", "performedBy" => "job" },
            { "id" => "work", "kind" => "action", "label" => "Import it", "performedBy" => "job" },
            { "id" => "waited", "kind" => "decision", "label" => "Only waited for the lock?", "performedBy" => "job" },
            { "id" => "stop", "kind" => "final", "label" => "Return", "performedBy" => "job" },
            { "id" => "adv", "kind" => "action", "label" => "Queue the next import", "performedBy" => "dispatcher" }
          ],
          "flows" => [
            { "id" => "f1", "from" => "start", "to" => "ready" },
            { "id" => "f2", "from" => "ready", "to" => "work", "guard" => "yes" },
            { "id" => "f3", "from" => "ready", "to" => "waited", "guard" => "no" },
            { "id" => "f4", "from" => "waited", "to" => "stop", "guard" => "yes" },
            { "id" => "f5", "from" => "waited", "to" => "adv", "guard" => "no" },
            { "id" => "f6", "from" => "work", "to" => "adv" }
          ]
        }]
      },
      "views" => [{ "id" => "parts", "type" => "map", "title" => "Parts", "description" => "", "category" => "overview",
                    "entities" => %w[job dispatcher] }],
      "walkthroughs" => [{
        "id" => "w", "title" => "Stop a duplicate", "summary" => "",
        "story" => { "text" => "x", "before" => "a", "after" => "b" },
        "marks" => [
          { "ref" => "activityNode:run:waited", "state" => "new" },
          { "ref" => "activityNode:run:stop", "state" => "new" },
          { "ref" => "activityFlow:run:f3", "state" => "changed" },
          { "ref" => "activityFlow:run:f4", "state" => "new" },
          { "ref" => "activityFlow:run:f5", "state" => "new" },
          { "ref" => "entity:throttle", "state" => "removed" },
          { "ref" => "relationship:r-disp-thr", "state" => "removed" },
          { "ref" => "entity:job", "state" => "changed", "note" => "Can return early." }
        ],
        "removed" => {
          "entities" => [{ "id" => "throttle", "kind" => "cache", "name" => "Throttle", "summary" => "" }],
          "relationships" => [{ "id" => "r-disp-thr", "kind" => "calls", "source" => "dispatcher",
                                "target" => "throttle", "label" => "Checks the key" }]
        },
        "scenes" => [
          { "id" => "flow", "title" => "Flow", "text" => "x", "view" => { "type" => "activity", "activity" => "run" } },
          { "id" => "parts", "title" => "Parts", "text" => "x", "view" => "parts" }
        ]
      }]
    }
  end

  def test_writes_the_model_before_the_change_and_drops_a_line_that_loses_an_end
    assert_equal [], errors(change040)
    walkthrough = Poney.canonical(change040)["walkthroughs"][0]
    before = walkthrough["before"]

    assert_equal(%w[job dispatcher throttle], before["entities"].map { |e| e["id"] })
    assert_equal(%w[r-job-disp r-disp-thr], before["relationships"].map { |r| r["id"] })
    run = before["behaviors"][0]
    assert_equal(%w[start ready work adv], run["nodes"].map { |n| n["id"] })
    # f3 ended at the new question: the model before cannot hold it.
    assert_equal(%w[f1 f2 f6], run["flows"].map { |f| f["id"] })
    refute walkthrough.key?("removed")
  end

  def test_gives_each_mark_the_state_of_the_two_models_and_lists_the_removed_entities_in_the_maps_it_shows
    doc = Poney.read(change040)
    states = doc.walkthroughs[0].marks.to_h { |mark| [mark.ref, mark.state] }

    assert_equal({ "activityFlow:run:f3" => "new", "entity:throttle" => "removed", "entity:job" => "changed" },
                 states.slice("activityFlow:run:f3", "entity:throttle", "entity:job"))
    assert_equal %w[job dispatcher throttle], doc.views.find { |view| view.id == "parts" }.entities
  end

  def test_keeps_a_tour_without_a_model_before_it
    doc = change040
    doc["walkthroughs"][0].merge!("kind" => "tour", "marks" => [], "removed" => {})
    assert_nil Poney.read(doc).walkthroughs[0].before
  end

  def test_does_not_change_the_document_it_upgrades
    doc = change040
    Poney.read(doc)
    assert_equal change040, doc
  end

  # The published examples as they were in format 0.4.0.
  def test_opens_the_examples_of_format_040_with_a_model_before_each_change
    %w[kestrel-commerce walkthrough].each do |name|
      old = Fixtures.json("#{Fixtures::ROOT}/fixtures/v0.4.0/#{name}.poney")
      assert_equal "0.4.0", old["poneyVersion"]
      assert_equal [], errors(old), name

      doc = Poney.read(old)
      assert_equal "0.5.0", doc.poney_version
      doc.walkthroughs.each do |walkthrough|
        walkthrough.kind == "change" ? refute_nil(walkthrough.before, name) : assert_nil(walkthrough.before, name)
      end
    end
  end

  def test_puts_a_removed_transition_back_in_its_state_machine
    doc = Poney.read(Fixtures.json("#{Fixtures::ROOT}/fixtures/v0.4.0/kestrel-commerce.poney"))
    walkthrough = doc.walkthroughs.first
    lifecycle = walkthrough.before.behaviors.find { |behavior| behavior.id == "order-lifecycle" }

    assert_includes lifecycle.transitions.map(&:id), "t-decline-cancel"
    refute_includes doc.model.behaviors.find { |b| b.id == "order-lifecycle" }.transitions.map(&:id), "t-decline-cancel"
    mark = walkthrough.marks.find { |m| m.ref == "transition:order-lifecycle:t-decline-cancel" }
    assert_equal "removed", mark.state
  end
end

class WriteTest < Minitest::Test
  def test_writes_what_it_read_and_reads_it_back_the_same
    %w[kestrel-commerce kestrel-gift-cards tour walkthrough].each do |name|
      doc = Poney.read(Fixtures.example(name))
      text = Poney.write(doc)
      assert text.end_with?("}\n"), name
      assert_equal doc, Poney.read(text), name
      assert_equal Poney.canonical(Fixtures.example(name)), Poney.to_h(doc), name
    end
  end

  def test_keeps_every_member_of_every_valid_conformance_document
    Fixtures.conformance_cases.select { |c| c["valid"] }.each do |c|
      json = Fixtures.conformance(c["file"])
      text = Poney.write(Poney.read(json))
      assert_equal Poney.canonical(json), JSON.parse(text), c["file"]
    end
  end

  def test_indents_by_two_spaces_members_in_the_formats_order
    text = Poney.write(Poney.read(Fixtures.minimal))
    assert_match(/\A\{\n  "poneyVersion": "0\.5\.0",\n  "project": \{\n    "id": /, text)
  end

  def test_keeps_the_data_of_extensions_it_does_not_know
    doc = Fixtures.conformance("valid/unknown-optional-extension.poney")
    text = Poney.write(Poney.read(doc))
    assert_equal Poney.canonical(doc), JSON.parse(text)
  end

  def test_refuses_to_write_a_document_a_reader_would_refuse
    doc = Poney.read(Fixtures.minimal)
    first, *rest = doc.model.entities
    doc = doc.with(model: doc.model.with(entities: [first.with(parent: "nowhere"), *rest]))

    error = assert_raises(Poney::InvalidDocumentError) { Poney.write(doc) }
    assert_equal "model.entities.0.parent", error.issues.first.path
  end

  def test_as_json_and_to_json_give_the_format
    doc = Poney.read(Fixtures.minimal)
    assert_equal Poney.to_h(doc), doc.as_json
    assert_equal Poney.to_h(doc), JSON.parse(doc.to_json)
    assert_equal Poney.to_h(doc.project), doc.project.as_json
  end
end
