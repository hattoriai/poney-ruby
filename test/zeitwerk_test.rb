# frozen_string_literal: true

require "test_helper"

# Every file defines the constant that its name says, so Zeitwerk can load
# it. Rails loads all code at boot in production (eager loading).
class ZeitwerkTest < Minitest::Test
  def test_every_file_loads_as_its_name_says
    Zeitwerk::Loader.eager_load_all
    assert defined?(Poney::Schema::Keywords)
  end
end
