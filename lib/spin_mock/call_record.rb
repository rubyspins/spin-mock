# frozen_string_literal: true
# strict: true

require_relative "matchers"

module SpinMock
  # Immutable record of a single method invocation observed by a Double or Spy.
  class CallRecord
    attr_reader :method_name, :args, :kwargs, :return_value, :raised_error

    def initialize(method_name:, args:, kwargs:, return_value: nil, raised_error: nil)
      @method_name = method_name
      @args = args.dup
      @kwargs = kwargs.dup
      @return_value = return_value
      @raised_error = raised_error
    end

    def matches?(method_name, with: nil, kwargs: nil)
      @method_name == method_name &&
        Matchers.args_match?(with, @args) &&
        Matchers.kwargs_match?(kwargs, @kwargs)
    end

    def describe = Matchers.format_call(@method_name, @args, @kwargs)
  end
end
