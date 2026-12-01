# frozen_string_literal: true

module Poney
  module Rules
    # R12: the project's default view exists.
    class DefaultView < Base
      def check
        id = doc["project"]["defaultView"]
        id.nil? || views.key?(id) ? [] : [error("project.defaultView", %(Unknown view "#{id}"))]
      end
    end
  end
end
