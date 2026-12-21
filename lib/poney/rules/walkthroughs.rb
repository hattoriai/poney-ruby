# frozen_string_literal: true

module Poney
  module Rules
    # R13, R14, R20: a walkthrough's marks and scenes point at elements of
    # the model or of its "before", each kind of walkthrough has what it
    # must, and a line in both models joins the same two elements.
    class Walkthroughs < Base
      def check
        each(doc["walkthroughs"], ["walkthroughs"]) do |walkthrough, path|
          Walkthrough.new(index, walkthrough, path).check
        end
      end
    end
  end
end
