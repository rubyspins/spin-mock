# frozen_string_literal: true
# strict: true

require_relative "call_record"
require_relative "errors"
require_relative "expectation"
require_relative "interface"
require_relative "matchers"
require_relative "stub_rule"

module SpinMock
  # Thread-safe store of stubs, expectations, and recorded calls for a Double or Spy.
  class MockState
    attr_reader :label, :interface

    def initialize(label, interface: nil)
      @lock = Mutex.new
      @label = label
      @interface = validate_interface(interface)
      @stubs = []
      @expectations = []
      @calls = []
      @refused = []
    end

    def validate_method!(method_name)
      sym = normalize_method_name(method_name)
      @interface&.check_method!(sym, @label)
      sym
    end

    # Keeps a call that nothing allows, and gives the message to raise with. The code under test
    # may rescue the error: verify! fails all the same.
    def refuse_call(method_name, args, kwargs, message)
      record_call(method_name, args, kwargs, raised_error: UnexpectedCallError.new(message))
      @lock.synchronize { @refused << Matchers.format_call(method_name, args, kwargs) }
      message
    end

    # Refuses a call that the interface does not declare.
    def check_call!(method_name, args, kwargs)
      declared = @interface
      return nil if declared.nil? || declared.allows?(method_name)

      raise InterfaceError, refuse_call(method_name, args, kwargs, declared.refusal(method_name, @label))
    end

    # What an expectation without an answer of its own falls back to: nil, after every other stub.
    def add_fallback(method_name, with: nil, kwargs: nil)
      rule = StubRule.new(pattern: build_pattern(method_name, with, kwargs))
      @lock.synchronize { @stubs.unshift(rule) }
      rule
    end

    def add_stub(method_name, with: nil, kwargs: nil, returns: UNSET, returns_sequence: nil, raises: nil, &block)
      pattern = build_pattern(method_name, with, kwargs)
      rule = StubRule.new(pattern:, returns:, returns_sequence:, raises:, handler: block)
      @lock.synchronize { @stubs << rule }
      rule
    end

    def add_expectation(method_name, with: nil, kwargs: nil, times: nil, at_least: nil, at_most: nil, never: false)
      pattern = build_pattern(method_name, with, kwargs)
      exp = Expectation.new(pattern:, times:, at_least:, at_most:, never:)
      @lock.synchronize { @expectations << exp }
      exp
    end

    def find_stub(method_name, args, kwargs)
      # Outside the lock: a matcher block may itself use the double.
      rules = @lock.synchronize { @stubs.dup }
      idx = rules.length - 1
      while idx >= 0
        rule = rules[idx]
        return rule if rule.is_a?(StubRule) && rule.matches?(method_name, args, kwargs) # strict: allow boxed Array[StubRule]

        idx -= 1
      end
      nil
    end

    def record_call(method_name, args, kwargs, return_value: nil, raised_error: nil)
      rec = CallRecord.new(method_name:, args:, kwargs:, return_value:, raised_error:)
      @lock.synchronize { @calls << rec }
      rec
    end

    def execute_and_record(sym, args, kwargs)
      value = yield
      record_call(sym, args, kwargs, return_value: value)
      value
    rescue StandardError, ScriptError => e # NotImplementedError is a ScriptError
      record_call(sym, args, kwargs, raised_error: e)
      raise
    end

    def calls(method_name = nil)
      unfiltered = method_name.nil?
      filter = unfiltered ? :"" : normalize_method_name(method_name)
      out = []
      @lock.synchronize do
        @calls.each do |rec|
          next unless rec.is_a?(CallRecord) # strict: allow boxed Array[CallRecord]

          out << rec if unfiltered || rec.method_name == filter
        end
      end
      out
    end

    def received?(method_name, with: nil, kwargs: nil, times: nil)
      sym = normalize_method_name(method_name)
      validate_with_args(with)
      validate_with_kwargs(kwargs)
      matched = count_received(sym, with, kwargs)
      return matched > 0 if times.nil?

      raise ArgumentError, "times must be a non-negative Integer" unless times.is_a?(Integer) && times >= 0

      matched == times
    end

    def knows_method?(method_name)
      sym = method_name.to_s.to_sym # strict: allow Symbol or String method name
      return @interface.allows?(sym) unless @interface.nil?

      @lock.synchronize { stubbed_or_expected?(sym) }
    end

    def verify!
      failures = collect_failures
      return true if failures.empty?

      raise ExpectationError, format_verification_failure(failures)
    end

    def reset!
      @lock.synchronize do
        @stubs.clear
        @expectations.clear
        @calls.clear
        @refused.clear
      end
      nil
    end

    def format_unexpected_call(method_name, args, kwargs)
      lines = ["Unexpected call on #{@label}: #{Matchers.format_call(method_name, args, kwargs)}"]
      append_registered_stubs(lines)
      lines.join("\n")
    end

    private

    def build_pattern(method_name, with, kwargs)
      sym = validate_method!(method_name)
      validate_with_args(with)
      validate_with_kwargs(kwargs)
      CallPattern.new(method_name: sym, with_args: with, with_kwargs: kwargs)
    end

    def validate_interface(iface)
      return nil if iface.nil?
      raise ArgumentError, "interface must be a SpinMock::Interface" unless iface.is_a?(Interface)

      iface
    end

    def normalize_method_name(raw)
      sym = raw.to_s.strip.to_sym # strict: allow Symbol or String method name
      raise ArgumentError, "method name must not be empty" if sym.empty?

      sym
    end

    def validate_with_args(with)
      return nil if with.nil? || with.is_a?(Array)

      raise ArgumentError, "with: must be an Array of expected positional arguments"
    end

    def validate_with_kwargs(kwargs)
      return nil if kwargs.nil? || kwargs.is_a?(Hash) || kwargs.is_a?(HashIncludingMatcher)

      raise ArgumentError, "kwargs: must be a Hash or SpinMock.hash_including(...)"
    end

    def count_received(sym, with, kwargs)
      count = 0
      calls(sym).each do |rec|
        count += 1 if rec.is_a?(CallRecord) && rec.matches?(sym, with:, kwargs:) # strict: allow boxed Array[CallRecord]
      end
      count
    end

    def stubbed_or_expected?(sym)
      @stubs.any? { |rule| rule.is_a?(StubRule) && rule.method_name == sym } || # strict: allow boxed Array[StubRule]
        @expectations.any? { |exp| exp.is_a?(Expectation) && exp.method_name == sym } # strict: allow boxed Array[Expectation]
    end

    def collect_failures
      failures = []
      recorded = calls
      @lock.synchronize { @expectations.dup }.each do |exp|
        next unless exp.is_a?(Expectation) # strict: allow boxed Array[Expectation]

        msg = exp.failure_message(recorded)
        failures << msg.to_s unless msg.nil?
      end
      @lock.synchronize { @refused.dup }.each { |call| failures << "unexpected call #{call}" }
      failures
    end

    def format_verification_failure(failures)
      lines = ["Expectations failed on #{@label}:"]
      failures.each { |msg| lines << "  - #{msg}" }
      append_actual_calls(lines)
      lines.join("\n")
    end

    def append_actual_calls(lines)
      recorded = calls
      if recorded.empty?
        lines << "Actual calls: (none)"
        return nil
      end
      lines << "Actual calls:"
      recorded.each { |rec| lines << "  - #{rec.describe}" if rec.is_a?(CallRecord) } # strict: allow boxed Array[CallRecord]
      nil
    end

    def append_registered_stubs(lines)
      @lock.synchronize do
        if @stubs.empty?
          lines << "No stubs are registered."
          return nil
        end
        lines << "Registered stubs:"
        @stubs.each { |rule| lines << "  - #{rule.describe}" if rule.is_a?(StubRule) } # strict: allow boxed Array[StubRule]
      end
      nil
    end
  end
end
