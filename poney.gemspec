# frozen_string_literal: true

require_relative "lib/poney/version"

Gem::Specification.new do |spec|
  spec.name = "poney"
  spec.version = Poney::VERSION
  spec.authors = ["Rui Freitas"]
  spec.license = "MIT"

  spec.summary = "The Poney format in Ruby: read, check and write Poney documents."
  spec.description = "Read, check and write Poney documents (software explained in diagrams), " \
                     "as the specification says."
  spec.homepage = "https://github.com/hattoriai/poney-ruby"
  spec.required_ruby_version = ">= 3.2"

  spec.metadata = {
    "homepage_uri" => spec.homepage,
    "changelog_uri" => "#{spec.homepage}/blob/main/CHANGELOG.md",
    "documentation_uri" => "https://github.com/hattoriai/poney",
    "rubygems_mfa_required" => "true"
  }

  spec.files = Dir["lib/**/*.rb", "data/spec/*.json", "guides/*.md", "README.md", "CHANGELOG.md", "LICENSE", "NOTICE"]
  spec.require_paths = ["lib"]

  spec.add_dependency "zeitwerk", "~> 2.6"
end
