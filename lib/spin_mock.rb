# frozen_string_literal: true
# strict: true

require_relative "spin_mock/version"
require_relative "spin_mock/errors"
require_relative "spin_mock/matchers"
require_relative "spin_mock/call_record"
require_relative "spin_mock/stub_rule"
require_relative "spin_mock/expectation"
require_relative "spin_mock/interface"
require_relative "spin_mock/registry"
require_relative "spin_mock/double"
require_relative "spin_mock/spy"

# Explicit test doubles, spies, and expectations for CRuby and Spinel.
module SpinMock
  def self.double(name = "double", interface: nil) = Double.new(name, interface:)
  def self.spy(target, name: nil, interface: nil) = Spy.new(target, name:, interface:)
  def self.interface(*method_names) = Interface.new(method_names)
  def self.anything = Matchers::ANYTHING
  def self.kind_of(klass) = KindOfMatcher.new(klass)
  def self.hash_including(expected) = HashIncludingMatcher.new(expected)
  def self.satisfying(description = nil, &) = PredicateMatcher.new(description, &)
end
