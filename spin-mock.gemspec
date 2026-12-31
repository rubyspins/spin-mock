require_relative "lib/spin_mock/version"

Gem::Specification.new do |spec|
  spec.name = "spin-mock"
  spec.version = SpinMock::VERSION
  spec.authors = ["Ruby Spins contributors"]
  spec.summary = "Explicit test doubles, spies, and expectations for CRuby and Spinel."
  spec.description = "Explicit injectable test doubles, spies, argument matchers, interface checks, " \
                     "and call-count expectations without global monkey-patching (mocha and minitest-mock " \
                     "equivalent for CRuby and Spinel)."
  spec.license = "MIT"
  spec.homepage = "https://github.com/rubyspins/spin-mock"
  spec.metadata["changelog_uri"] = "https://github.com/rubyspins/spin-mock/blob/main/CHANGELOG.md"
  spec.metadata["source_code_uri"] = spec.homepage
  spec.required_ruby_version = ">= 3.4"

  # Explicit file list works before the first git commit and ships both require spellings.
  spec.files = [
    "CHANGELOG.md",
    "LICENSE",
    "README.md",
    "spin.toml",
    "spin-mock.rb",
    "spin_mock.rb",
    *Dir.glob("lib/**/*.rb", base: __dir__).sort,
    *Dir.glob("sig/**/*.rbs", base: __dir__).sort
  ].uniq
  spec.require_paths = ["lib"]
  # rbs -I sig validate checks the signatures in sig/ (bin/verify runs it).
  spec.add_development_dependency "rbs", ">= 3.4", "< 5"
  spec.metadata["rubygems_mfa_required"] = "true"
end
