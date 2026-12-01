# frozen_string_literal: true

module Poney
  module Rules
    # R13, R14: a walkthrough's marks, scenes and removed elements point at
    # real elements, and a change and a tour each say what they must.
    class Walkthroughs < Base
      def check
        each(doc["walkthroughs"], ["walkthroughs"]) do |walkthrough, path|
          Walkthrough.new(index, walkthrough, path).check
        end
      end
    end
  end
end
