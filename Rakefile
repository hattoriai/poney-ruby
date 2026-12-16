# frozen_string_literal: true

require "bundler/gem_tasks"
require "rake/testtask"
require "fileutils"
require "json"
require "open-uri"
require "open3"
require "rubocop/rake_task"

SPEC_REPOSITORY = "hattoriai/poney"
SPEC_EXAMPLES = %w[kestrel-commerce.poney kestrel-gift-cards.poney tour.poney walkthrough.poney].freeze

Rake::TestTask.new(:test) do |t|
  t.libs << "test"
  t.test_files = FileList["test/**/*_test.rb"]
  t.warning = true
end

RuboCop::RakeTask.new

task default: %i[test rubocop]

namespace :poney do
  desc <<~DESC
    Copy the Poney specification files from a tagged release.

      rake "poney:spec[v0.7.0]"
      rake "poney:spec[v0.7.0,../poney]"

    It copies, from the tag given: spec/poney.schema.json to
    data/spec/poney.schema.json, spec/conformance/ to test/conformance/, and
    spec/examples/*.poney to test/fixtures/examples/. It then writes
    data/spec/source.json with the tag. Without a checkout, it downloads the
    files from GitHub; with one, it reads them with `git show <tag>:<path>`.
  DESC
  task :spec, [:tag, :from] do |_task, args|
    tag = args[:tag] or abort 'Usage: rake "poney:spec[<tag>]" or rake "poney:spec[<tag>,<path to a Poney checkout>]"'
    checkout = args[:from]

    read = lambda do |path|
      if checkout
        out, status = Open3.capture2e("git", "-C", checkout, "show", "#{tag}:#{path}")
        status.success? ? out : abort("git show #{tag}:#{path} in #{checkout}: #{out.strip}")
      else
        URI.open("https://raw.githubusercontent.com/#{SPEC_REPOSITORY}/#{tag}/#{path}", &:read)
      end
    end

    write = lambda do |path, body|
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, body)
    end

    write.call("data/spec/poney.schema.json", read.call("spec/poney.schema.json"))

    manifest = read.call("spec/conformance/manifest.json")
    FileUtils.rm_rf("test/conformance")
    write.call("test/conformance/manifest.json", manifest)
    JSON.parse(manifest)["cases"].each do |c|
      write.call("test/conformance/#{c["file"]}", read.call("spec/conformance/#{c["file"]}"))
    end

    SPEC_EXAMPLES.each { |file| write.call("test/fixtures/examples/#{file}", read.call("spec/examples/#{file}")) }
    write.call("data/spec/source.json", "#{JSON.generate("repository" => SPEC_REPOSITORY, "tag" => tag)}\n")

    puts "Copied the Poney specification at #{tag}"
  end

  desc "Check that the changelog and the README are ready for a release of this version"
  task :release_check do
    require_relative "lib/poney/version"
    version = Poney::VERSION
    problems = []

    heading = File.foreach("CHANGELOG.md").find { |line| line.start_with?("## ") }.to_s.strip
    unless heading.match?(/\A## \[#{Regexp.escape(version)}\] - \d{4}-\d{2}-\d{2}\z/)
      problems << "The first heading of CHANGELOG.md is #{heading.inspect}, not \"## [#{version}] - <date>\""
    end

    series = version.split(".").first(2).join(".")
    Dir["README.md", "guides/*.md"].each do |file|
      File.read(file).scan(/gem "poney", "~> ([\d.]+)"/).flatten.uniq.each do |requirement|
        problems << "#{file} asks for \"~> #{requirement}\", not \"~> #{series}\"" unless requirement == series
      end
    end

    if problems.any?
      abort "Poney #{version} is not ready for a release:\n\n#{problems.map do |p|
        "  * #{p}"
      end.join("\n")}"
    end
    puts "Poney #{version} is ready for a release"
  end
end

# `rake release` (Bundler) checks that the checkout is clean and the tag is
# new, then tags, pushes and publishes. The changelog check runs first.
Rake::Task["release"].enhance(["poney:release_check"]) if Rake::Task.task_defined?("release")
