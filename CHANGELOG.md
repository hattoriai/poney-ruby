# Changelog

All notable changes to Poney for Ruby are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the library follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
The Poney format has its own version (`Poney.format_version`).

## [Unreleased]

### Added

- `Poney.read`: a conforming reader of the Poney format 0.5.0, from the
  specification of Poney v0.8.0. It upgrades 0.1.0, 0.2.0, 0.3.0 and 0.4.0
  documents, checks the shape against the format's published JSON Schema (a
  member the format does not know is an error), makes the canonical form, and
  applies rules R1–R20, W1 and the extension rules of §8.4. It raises
  `Poney::InvalidDocumentError` with every issue.
- The model before a change: `Poney::Walkthrough#before`, a `Poney::Model`
  of the system before the change, in place of `removed`. It follows the
  rules of a model, at paths such as `walkthroughs.0.before.entities.3`, and
  a view can name its elements. A change, and a design with a base, has one;
  a tour and a design of a new system have none (R14). A mark agrees with the
  two models (R13), and a line in both models joins the same two elements
  (R20). A 0.4.0 change is upgraded as the specification says: `before` is
  the model without what its marks call new, with what `removed` held.
- `Poney.check` and `Poney.valid?`: every issue, errors and warnings, each
  with its path and often a hint.
- `Poney.canonical`: the canonical form as JSON.
- `Poney.write` and `Poney.to_h`: a document back to `.poney` text, checked
  first; indented, members in the format's order, data of unknown extensions
  kept. Records also have `as_json` and `to_json`.
- Immutable records (`Data`) for the whole document: `Poney::Document`, the
  model (`Poney::Model::*`), the views (`Poney::View::*`), the walkthroughs
  and their scenes (`Poney::Walkthrough::*`, `Poney::Scene::*`) and the
  presentation.
- `Poney::Ref`: refs such as `"entity:order-service"`, read and written.
- `rake poney:spec`: copies the schema, the conformance suite and the
  examples from a tagged release of Poney.
