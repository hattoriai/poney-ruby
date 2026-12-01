# frozen_string_literal: true

module Poney
  # @api private
  #
  # After the shape check and its defaults, the rest of the canonical form
  # (§5.8), so every reader sees one shape:
  #
  # * code is a diff ("hunks") or an excerpt ("start" and "text"), never
  #   both; an excerpt becomes one hunk of unchanged lines;
  # * a view written inside a walkthrough moves into "views", named after
  #   its walkthrough or scene, and the walkthrough points at it by id.
  module Canonical
    class << self
      # Fills in the defaults that the published schema does not give,
      # though the specification does: +walkthroughs+ and a scene's +code+
      # are <tt>[]</tt>. The schema is made from the reference
      # implementation, where a default above a value that it transforms (a
      # code block) is not written out.
      def defaults(doc)
        walkthroughs = doc.fetch("walkthroughs", []).map do |w|
          w.merge("scenes" => w.fetch("scenes").map { |s| s.key?("code") ? s : s.merge("code" => []) })
        end
        doc.merge("walkthroughs" => walkthroughs)
      end

      # Checks the code blocks, which JSON Schema cannot say: diff or excerpt.
      def check_code(doc)
        doc["walkthroughs"].each_with_index.flat_map do |w, i|
          w["scenes"].each_with_index.flat_map do |s, j|
            s["code"].each_with_index.filter_map do |code, k|
              next if diff_or_excerpt?(code)

              Issue.error(
                Issue.path(["walkthroughs", i, "scenes", j, "code", k]),
                %(Give "hunks" (a diff), or "start" and "text" (an excerpt), not both),
                %(A diff shows a change; an excerpt shows a file as it is, from line "start".)
              )
            end
          end
        end
      end

      # The canonical form of a document whose shape is right.
      def canonical(doc)
        placed = []

        walkthroughs = doc["walkthroughs"].map do |w|
          overview = place(w["overview"], "#{w["id"]}.overview", w["title"], placed)

          scenes = w["scenes"].map do |s|
            view = place(s["view"], "#{w["id"]}.#{s["id"]}", s["title"], placed)
            put_optional(s, "view", view).merge("code" => s["code"].map { |c| hunks(c) })
          end

          put_optional(w, "overview", overview).merge("scenes" => scenes)
        end

        doc.merge("walkthroughs" => walkthroughs, "views" => doc["views"] + placed)
      end

      private

      def diff_or_excerpt?(code)
        if code.key?("hunks")
          !code.key?("text") && !code.key?("start")
        else
          code.key?("text") && code.key?("start")
        end
      end

      def place(view, id, title, placed)
        return view unless view.is_a?(Hash)

        view = { "id" => id, "title" => title }.merge(view)
        placed << view
        view["id"]
      end

      def put_optional(map, key, value)
        value.nil? ? map.except(key) : map.merge(key => value)
      end

      # An excerpt: its lines, numbered from "start", as one hunk of
      # unchanged lines.
      def hunks(code)
        return code unless code.key?("text") && code.key?("start")

        # JSON may write the line number as 3.0.
        start = code["start"].truncate
        text = code["text"].delete_suffix("\n")
        lines = text.empty? ? [""] : text.split("\n", -1)

        code.except("text", "start").merge(
          "hunks" => [{ "lines" => lines.each_with_index.map do |line, i|
            { "kind" => "ctx", "new" => start + i, "text" => line }
          end }]
        )
      end
    end
  end
end
