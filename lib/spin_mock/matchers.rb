# frozen_string_literal: true
# strict: true

module SpinMock
  # Matches any single argument value.
  class AnythingMatcher
    def match?(_actual) = true
    def describe = "anything"
  end

  # Matches any value where `actual.is_a?(klass)` is true.
  class KindOfMatcher
    attr_reader :klass

    def initialize(klass)
      raise ArgumentError, "kind_of expects a Class or Module" unless klass.is_a?(Module)

      @klass = klass
    end

    def match?(actual)
      actual.is_a?(@klass) # strict: allow user matcher compares arbitrary call argument
    end

    def describe = "kind_of(#{@klass})"
  end

  # Matches any Hash containing all expected key/value pairs (supporting nested matchers).
  class HashIncludingMatcher
    attr_reader :expected

    def initialize(expected)
      raise ArgumentError, "hash_including expects a Hash" unless expected.is_a?(Hash)

      @expected = {}
      expected.each { |k, v| @expected[k] = v } # strict: allow validated Hash copy
    end

    def match?(actual)
      return false unless actual.is_a?(Hash)

      @expected.all? do |key, exp_val|
        actual.key?(key) && Matchers.value_matches?(exp_val, actual[key]) # strict: allow arbitrary hash keys/values
      end
    end

    def describe = "hash_including(#{Matchers.format_value(@expected)})"
  end

  # Matches a value using a user-supplied predicate block.
  class PredicateMatcher
    def initialize(description, &predicate)
      raise ArgumentError, "satisfying requires a block" unless block_given?

      @description = description
      @predicate = predicate
    end

    def match?(actual)
      @predicate.call(actual) ? true : false # strict: allow user predicate block
    end

    def describe = @description.nil? ? "satisfying(<proc>)" : "satisfying(#{@description})"
  end

  # Pairs expected method name, positional args, and keyword args for stubs and expectations.
  class CallPattern
    attr_reader :method_name, :with_args, :with_kwargs

    def initialize(method_name:, with_args: nil, with_kwargs: nil)
      @method_name = method_name
      @with_args = with_args
      @with_kwargs = with_kwargs
    end

    def matches?(method_name, args, kwargs)
      @method_name == method_name &&
        Matchers.args_match?(@with_args, args) &&
        Matchers.kwargs_match?(@with_kwargs, kwargs)
    end

    def describe
      args_desc = @with_args.nil? ? "<any>" : Matchers.format_value(@with_args)
      return "#{@method_name}(#{args_desc})" if @with_kwargs.nil?

      "#{@method_name}(#{args_desc}, kwargs: #{Matchers.format_value(@with_kwargs)})"
    end
  end

  # Argument matching and diagnostic formatting helpers.
  module Matchers
    ANYTHING = AnythingMatcher.new

    def self.matcher_object?(value)
      value.is_a?(AnythingMatcher) || value.is_a?(KindOfMatcher) ||
        value.is_a?(HashIncludingMatcher) || value.is_a?(PredicateMatcher)
    end

    def self.value_matches?(expected, actual)
      return true if actual.equal?(expected) # a Proc that is itself the argument is not asked
      return expected.match?(actual) if matcher_object?(expected) # strict: allow matcher object dispatch
      return expected.call(actual) ? true : false if expected.is_a?(Proc) # strict: allow user predicate lambda

      parts_match?(expected, actual)
    end

    # Looks inside an Array or a Hash, so that a matcher may stand for one of their values.
    def self.parts_match?(expected, actual)
      return args_match?(expected, actual) if expected.is_a?(Array) && actual.is_a?(Array)
      return kwargs_match?(expected, actual) if expected.is_a?(Hash) && actual.is_a?(Hash)

      actual == expected # strict: allow arbitrary argument equality
    end
    private_class_method :parts_match?

    def self.args_match?(expected_args, actual_args)
      return true if expected_args.nil?
      return false unless expected_args.length == actual_args.length

      idx = 0
      while idx < expected_args.length
        return false unless value_matches?(expected_args[idx], actual_args[idx])

        idx += 1
      end
      true
    end

    def self.kwargs_match?(expected_kwargs, actual_kwargs)
      return true if expected_kwargs.nil?
      return expected_kwargs.match?(actual_kwargs) if expected_kwargs.is_a?(HashIncludingMatcher)
      return false unless expected_kwargs.is_a?(Hash)
      return false unless expected_kwargs.length == actual_kwargs.length # strict: allow validated Hash length

      expected_kwargs.all? do |key, exp_val| # strict: allow validated Hash
        actual_kwargs.key?(key) && value_matches?(exp_val, actual_kwargs[key]) # strict: allow arbitrary keyword values
      end
    end

    def self.format_value(value)
      return value.describe if matcher_object?(value) # strict: allow matcher object describe

      case value
      when Proc then "<proc>"
      when Array then format_array(value)
      when Hash then format_hash(value)
      else value.inspect # strict: allow arbitrary argument inspection
      end
    end

    def self.format_array(array)
      items = array.map { |item| format_value(item) }
      "[#{items.join(", ")}]"
    end
    private_class_method :format_array

    def self.format_hash(hash)
      pairs = hash.map { |k, v| "#{format_value(k)} => #{format_value(v)}" } # strict: allow arbitrary hash entries
      "{#{pairs.join(", ")}}"
    end
    private_class_method :format_hash

    def self.format_call(method_name, args, kwargs)
      parts = args.map { |a| format_value(a) }
      kwargs.each { |k, v| parts << "#{k}: #{format_value(v)}" } # strict: allow keyword argument formatting
      "#{method_name}(#{parts.join(", ")})"
    end
  end
end
