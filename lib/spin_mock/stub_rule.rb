# frozen_string_literal: true
# strict: true

require_relative "matchers"

module SpinMock
  # Sentinel object distinguishing omitted return values from explicit `returns: nil`.
  UNSET = Object.new

  # Action executed when a stub or expectation matches a method call.
  class StubRule
    attr_reader :pattern

    def initialize(pattern:, returns: UNSET, returns_sequence: nil, raises: nil, handler: nil)
      @lock = Mutex.new
      @pattern = pattern
      @returns = returns
      @sequence = normalize_sequence(returns_sequence)
      @raises = raises
      @handler = handler
      @invocations = 0
    end

    def method_name = @pattern.method_name
    def matches?(method_name, args, kwargs) = @pattern.matches?(method_name, args, kwargs)
    def describe = @pattern.describe

    def execute(args, kwargs, &)
      index = @lock.synchronize { (@invocations += 1) - 1 }
      raise_configured_error unless @raises.nil?
      return invoke_handler(args, kwargs, &) unless @handler.nil?
      return next_sequence_value(index) unless @sequence.nil?
      return nil if @returns.equal?(UNSET)

      @returns
    end

    private

    def normalize_sequence(raw)
      return nil if raw.nil?
      raise ArgumentError, "returns_sequence must be a non-empty Array" unless raw.is_a?(Array) && !raw.empty?

      raw.dup
    end

    def next_sequence_value(index)
      seq = @sequence
      return nil if seq.nil?

      clamped = index < seq.length ? index : seq.length - 1
      seq[clamped]
    end

    def invoke_handler(args, kwargs, &)
      if kwargs.empty?
        @handler.call(*args, &) # strict: allow dynamic user stub block
      else
        @handler.call(*args, **kwargs, &) # strict: allow dynamic user stub block
      end
    end

    def raise_configured_error
      err = @raises
      if err.is_a?(Exception) || err.is_a?(Class) # strict: allow user exception instance or class
        raise err # strict: allow raising configured exception
      end

      raise StandardError, err.to_s # strict: allow error message string
    end
  end
end
