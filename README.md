# Poney for Ruby

![Poney: software, explained in diagrams](media/banner.png)

**Read, check and write Poney documents in Ruby.**

[Poney](https://github.com/hattoriai/poney) is an open format for
explaining software with diagrams. A coding agent reads a repository and
writes a `.poney` file: a model of the system, its views, and walkthroughs
that explain one change, or tour the code as it is. This library reads those
files as the specification says, so your Ruby or Rails app can check them,
show their story, and write them back.

It draws nothing. Poney's JavaScript packages draw the diagrams; the
`<poney-diagram>` element shows one in any page, a Rails view included.

> Early release. Before 1.0, a minor version may change the API.

It is the Ruby version of [Poney for Elixir](https://github.com/hattoriai/poney-elixir),
with the same checks and the same messages.

## Install

You need Ruby 3.2+. The library loads its files with Zeitwerk, its only run-time dependency.

```ruby
gem "poney", "~> 0.1"
```

## Read a document

```ruby
doc = Poney.read(File.read("change.poney"))

doc.project.name
#=> "Kestrel Commerce"
```

`Poney.read` takes JSON text or decoded JSON (a `Hash`; symbol keys are
read as strings). It returns the document in its canonical form, as
immutable records (`Data`): every default is filled in, and a view written
inside a walkthrough scene is in `doc.views`, so a scene's `view` is always
the id of one.

When a document is not valid, `Poney.read` raises
`Poney::InvalidDocumentError` with every problem, where it is and how to fix
it:

```ruby
begin
  Poney.read(json)
rescue Poney::InvalidDocumentError => e
  e.issues.each { |issue| puts issue }
  #=> model.relationships.4.target: Unknown entity "paymnets"

  e.issues.first.hint
  #=> "Did you mean \"payments\"?"
end
```

`Poney.check` returns the issues without raising, warnings too, such as an
extension's entity kind with no style. `Poney.valid?` says if `read` accepts
a document.

```ruby
Poney.check(json).each do |issue|
  puts "#{issue.severity} #{issue.path}: #{issue.message} #{issue.hint}"
end
```

## Walk a walkthrough

```ruby
doc.walkthroughs.each do |walkthrough|
  puts walkthrough.title
  puts walkthrough.story.text

  walkthrough.scenes.each do |scene|
    puts "#{scene.title}: #{scene.text}"
    scene.callouts.each { |callout| puts "  #{callout.target}: #{callout.text}" }
  end
end
```

A walkthrough names elements by refs such as `"entity:order-service"`;
`Poney::Ref` reads and writes them. [Walkthroughs](guides/walkthroughs.md)
shows the parts of a scene and how to show them in a Rails view.

## Write a document

Records are immutable. Change one with `with`:

```ruby
doc = doc.with(project: doc.project.with(name: "Kestrel"))
File.write("change.poney", Poney.write(doc))
```

`Poney.write` checks the document first: it writes only what a reader
accepts, and raises `Poney::InvalidDocumentError` if not. The text is
indented JSON with members in the format's order, so it diffs well. Reading
a file and writing it keeps everything in it, the data of extensions this
library does not know too.

`Poney.to_h(doc)` (or `doc.as_json`) gives the document as JSON hashes,
without a check. So `render json: doc` in a Rails controller sends the
document in the format.

## In a Rails app

Store the text, and check it when it comes in:

```ruby
class Explanation < ApplicationRecord
  validate :poney_document_is_valid

  def document = @document ||= Poney.read(body)

  private

  def poney_document_is_valid
    Poney.check(body.to_s).select(&:error?).first(10).each do |issue|
      errors.add(:body, issue.to_s)
    end
  end
end
```

`Poney.read` keeps no state and changes nothing it gets, so it is safe in
threads (Puma) and in jobs.

## What "as the specification says" means

Reading a document takes the specification's steps, in order:

1. A document for format 0.1.0, 0.2.0, 0.3.0 or 0.4.0 is upgraded to the
   current version, 0.5.0. A 0.4.0 change gets the model of the system
   before it, in place of `removed`.
2. Its shape must match the format's published JSON Schema. A member the
   format does not know is an error.
3. Code in a scene is a diff or an excerpt, not both.
4. The canonical form: defaults filled in, inline views moved into `views`,
   excerpts turned into hunks of unchanged lines.
5. The rules JSON Schema cannot say (R1–R20): unique ids, references that
   exist, well-formed behaviors, class members, repositories, timelines,
   map figures, deployments and walkthroughs, declared extensions. The
   model before a change follows the same rules as the model.

The library reads the schema file itself (`data/spec/poney.schema.json`),
copied from a tagged release of Poney, and runs the specification's
conformance suite in its tests. [Conformance](guides/conformance.md) says how
the copy is kept up to date.

## Limits

- **Extensions.** This library knows no extension yet. A document that
  requires one is refused; an optional one is kept, unchecked, with a warning.
- **Lints.** It does not report the format's lints (§9.3), such as a scene
  that shows too much. Poney's CLI does.
- **Drawing.** None: use Poney's JavaScript packages.

## Development

```sh
bundle install
bundle exec rake        # the tests, then RuboCop
```

## License

MIT. See [LICENSE](LICENSE).
