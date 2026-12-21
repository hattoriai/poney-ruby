# Conformance

The [Poney specification](https://github.com/hattoriai/poney/blob/main/spec/SPEC.md)
defines a conforming reader (§2): it accepts every valid document, refuses
every invalid one, reports problems with their paths, and keeps data it does
not understand when it writes a document back. This library is one.

## The copy of the standard

Three parts of the specification live in this repository, copied from a
tagged release of Poney:

| From Poney | Here | Used for |
|---|---|---|
| `spec/poney.schema.json` | `data/spec/poney.schema.json` | The shape check, at run time |
| `spec/conformance/` | `test/conformance/` | The conformance tests |
| `spec/examples/*.poney` | `test/fixtures/examples/` | Tests on real documents |

`data/spec/source.json` says which release they come from.
`test/fixtures/v0.4.0/` holds two of the examples as they were in format
0.4.0, to test the upgrade; `rake poney:spec` does not change them. To take a
newer release:

```sh
bundle exec rake "poney:spec[v0.8.0]"
bundle exec rake test
```

`rake poney:spec` downloads the files from GitHub, or reads them from a local
checkout: `rake "poney:spec[v0.8.0,../poney]"`.

## How the library reads the schema

The library reads the published JSON Schema with its own small
interpreter, for the keywords that schema uses. It fails to load when a new
schema uses a keyword it does not know, so the check never weakens quietly.
Reading the schema itself, it can:

- name the member at fault inside a union (a view with a wrong field gets
  that field's error, not "matches none of ten forms");
- fill in the defaults in the same walk: the canonical form;
- need no dependency at run time.

The schema's patterns are JavaScript regular expressions. The library reads
`^` and `$` as the start and the very end of the text (`\A` and `\z` in
Ruby), as JavaScript does: an identifier with a newline in it is not an
identifier.

The tests check the interpreter against a full JSON Schema validator
(json_schemer): on hundreds of random changes to a real document, both must
agree on whether the shape fits. Set `PONEY_SCHEMA_RUNS` to change the
number of changes, and `SEED` to run the same changes again.

Two defaults of the specification are not in the schema of Poney v0.8.0:
`walkthroughs` and a scene's `code` are `[]` when they are missing. The
schema is made from the reference reader, which does not write out a
default above a value that it transforms. The library fills in these two
after the shape check.

## The other rules

The rules that JSON Schema cannot say (§9.2: unique ids, references, behaviors,
walkthroughs; §8.4: extensions) are written after Poney's reference reader
in TypeScript, as in Poney for Elixir. The conformance suite lists the paths
each invalid document must report.
