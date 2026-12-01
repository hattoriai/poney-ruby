# frozen_string_literal: true

require "test_helper"

# Poney::Schema reads the published JSON Schema with its own small
# interpreter. A full validator (json_schemer) is the reference: on any
# change to a real document, both must agree on whether the shape fits.
class SchemaTest < Minitest::Test
  BASE = Fixtures.example("kestrel-commerce").freeze
  VALUES = [42, true, "Not An Id", [], {}, nil, "zz"].freeze
  RUNS = Integer(ENV.fetch("PONEY_SCHEMA_RUNS", "400"))

  def paths(value, at = [])
    case value
    when Hash then value.flat_map { |k, v| [at + [k], *paths(v, at + [k])] }
    when Array then value.each_with_index.flat_map { |v, i| [at + [i], *paths(v, at + [i])] }
    else []
    end
  end

  def change(doc, path, operation)
    doc = deep_copy(doc)
    *parents, last = path
    container = parents.reduce(doc) { |node, key| node[key] }

    case operation
    in [:delete] then container.is_a?(Hash) ? container.delete(last) : container.delete_at(last)
    in [:set, value] then container[last] = value
    in [:unknown_member] then container[last]["colour"] = "red" if container[last].is_a?(Hash)
    end
    doc
  end

  def test_agrees_with_a_full_json_schema_validator_on_any_change_to_a_real_document
    seed = Integer(ENV.fetch("SEED", Random.new_seed.to_s)) % (2**32)
    random = Random.new(seed)
    all = paths(BASE)

    RUNS.times do
      path = all.sample(random: random)
      op = [[:delete], [:unknown_member], [:set, VALUES.sample(random: random)]].sample(random: random)
      doc = change(BASE, path, op)
      canonical, issues = Poney::Schema.check(doc)
      reference = Fixtures.schemer.valid?(doc)

      assert_equal reference, issues.empty?,
                   "#{path.inspect} #{op.inspect} (seed #{seed}): " \
                   "Poney::Schema #{issues.map(&:to_s)}, json_schemer #{reference}"

      # Filling in the defaults keeps a valid document valid.
      assert Fixtures.schemer.valid?(canonical), "#{path.inspect} #{op.inspect}" if issues.empty?
    end
  end

  def test_knows_every_keyword_of_the_published_schema
    assert_equal [], Poney::Schema::Keywords.unknown(Poney::Schema.schema, Poney::Schema::KNOWN)
    assert_equal [["#/properties/a", "uniqueItems"]],
                 Poney::Schema::Keywords.unknown({ "properties" => { "a" => { "uniqueItems" => true } } },
                                                 %w[properties])
  end

  def test_an_identifier_with_a_final_newline_is_not_an_identifier_as_in_javascript
    doc = deep_copy(BASE)
    doc["project"]["id"] = "kestrel\n"
    assert_equal ["project.id"], Poney::Schema.check(doc)[1].map(&:path)

    doc["project"]["id"] = "line\nkestrel"
    assert_equal ["project.id"], Poney::Schema.check(doc)[1].map(&:path)
  end
end
