# Walkthroughs

A walkthrough explains software as a story in scenes. There are three kinds:

- **A change** (`kind: "change"`) explains one change, such as a pull
  request: what changes for a person (`story.before` and `story.after`), a
  verdict, then the scenes. It has two models: the document's model is the
  system *after* the change, and `before` (a `Poney::Model`) is the system
  *before* it. An element that the change keeps has the same id in both.
  What the change adds, changes or removes follows from the two models;
  `marks` add a note, or mark as changed an element whose description
  stayed the same (its code changed).
- **A tour** (`kind: "tour"`) explains code as it is, to someone new to it.
  It has no `before` and no marks, and its code is only unchanged lines.
- **A design** (`kind: "design"`) explains a change before its code exists, for
  a person to approve. Its code is only unchanged lines. `source.base` is the
  commit it starts from, and `before` the system at that commit; without a
  base, the design is for a new system, which has no `before` and no marks.
  `options` holds what it considered and did not choose. A change can name
  the design it builds in `source.design`.

```ruby
doc = Poney.read(File.read("change.poney"))
walkthrough = doc.walkthroughs.first

before = walkthrough.before.entities.map(&:id)
after = doc.model.entities.map(&:id)
after - before #=> the ids of the entities the change adds
before - after #=> the ids of the entities it removes
```

## A scene

| Field | What it is |
|---|---|
| `title`, `text` | The scene's title, and its point in plain words |
| `view` | The id of the view it shows, or `nil` for a scene of code only |
| `focus` | Refs to frame and keep bright; the rest of the view dims |
| `callouts` | Numbered notes on elements, in reading order |
| `code` | Code to read, as diff hunks (an excerpt is one hunk of `"ctx"` lines) |
| `proof` | Tests, checks, runs; `missing: true` marks proof that does not exist yet |
| `cases` | What the code does in each case |
| `trace` | A path the reader can play, step by step |
| `effects`, `badges` | Emphasis by meaning (`"slow"`, `"failing"`…) and short facts on elements |
| `question`, `questions` | A decision for a reviewer, or a check of understanding in a tour |
| `risk` | `"look"` when the scene needs a close look, else `"routine"` |

## Refs

Scenes and marks name elements by refs, such as `"entity:order-service"` or
`"transition:order-lifecycle:t-retry"`. `Poney::Ref` reads them:

```ruby
ref = Poney::Ref.parse("entity:order-service")
doc.model.entities.find { |e| e.id == ref.id }.name
#=> "Order service"
```

`Poney::Ref.parse` gives `nil` for text that is not a ref;
`Poney::Ref.parse!` raises `ArgumentError`.

A ref may name an element of the model or of `walkthrough.before`: a mark
or a scene can name an element that the change removes.

## Show a scene in a Rails view

The library has the story; Poney's `<poney-diagram>` element draws the
picture. In a Rails view, write the scene's text with your own markup, and
give the element the document and the scene:

```erb
<% @walkthrough.scenes.each do |scene| %>
  <article>
    <h2><%= scene.title %></h2>
    <p><%= scene.text %></p>

    <% if scene.view %>
      <poney-diagram id="scene-<%= scene.id %>"
                     walkthrough="<%= @walkthrough.id %>"
                     scene="<%= scene.id %>"
                     data-turbo-permanent>
        <script type="application/json"><%= raw @json %></script>
      </poney-diagram>
    <% end %>
  </article>
<% end %>
```

`@json` is the document's JSON text, safe inside a `<script>` element:

```ruby
# "</" written as "<\/" is the same JSON, and text in the document
# (written by an agent) cannot close the script element.
@json = Poney.write(doc).gsub("</", "<\\/")
```

The element sends `poney-select` and `poney-hover` events with the ref the
reader clicks or points at; a Stimulus controller can act on them. Load the
element's `poney.js` and `poney.css` from the npm package
`@hattoriai/poney-element` (with importmap: `bin/importmap pin
@hattoriai/poney-element`).
