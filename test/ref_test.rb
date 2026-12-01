# frozen_string_literal: true

require "test_helper"

class RefTest < Minitest::Test
  KEYS = %w[entity:order-service relationship:r1 useCase:checkout dataFlow:f1 dataRelation:d1 behavior:b1
            dataType:orders dataType:orders#status group:arch:zone-a message:checkout:m1 fragment:checkout:f1
            state:order-lifecycle:paid transition:order-lifecycle:t-retry activityNode:a:n1 activityFlow:a:f1].freeze

  def test_every_form_reads_and_writes_back_the_same
    KEYS.each do |key|
      ref = Poney::Ref.parse(key)
      refute_nil ref, key
      assert_equal key, ref.to_s
    end
  end

  def test_text_that_is_not_a_ref
    ["entity", "entity:", "planet:earth", "state:only-machine", "group:view", nil].each do |text|
      assert_nil Poney::Ref.parse(text), text.inspect
    end
    assert_raises(ArgumentError) { Poney::Ref.parse!("planet:earth") }
  end

  def test_parts
    assert_equal Poney::Ref.new(kind: :transition, behavior: "order-lifecycle", id: "t-retry"),
                 Poney::Ref.parse("transition:order-lifecycle:t-retry")
    assert_equal "dataType:orders#status", Poney::Ref.new(kind: :data_type, id: "orders", field: "status").to_s
  end
end
