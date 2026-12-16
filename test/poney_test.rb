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
    assert_equal "0.4.0", doc.poney_version
    assert_equal "component", doc.model.entities.first.kind
    assert_equal "0.4.0", Poney.format_version
  end

  def test_opens_a_020_or_030_document_by_changing_its_version_only
    %w[0.2.0 0.3.0].each do |version|
      doc = Poney.read(Fixtures.minimal.merge("poneyVersion" => version))
      assert_equal "0.4.0", doc.poney_version
      assert_equal Poney.read(Fixtures.minimal).with(poney_version: nil), doc.with(poney_version: nil)
    end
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
    assert_match(/\A\{\n  "poneyVersion": "0\.4\.0",\n  "project": \{\n    "id": /, text)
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
