# frozen_string_literal: true
# strict: true

require_relative "call_record"
require_relative "matchers"

module SpinMock
  # Call-count and argument expectation verified by Double#verify! / Spy#verify!.
  class Expectation
    attr_reader :pattern

    def initialize(pattern:, times: nil, at_least: nil, at_most: nil, never: false)
      @pattern = pattern
      validate_option_combinations(times, at_least, at_most, never)
      @exact = resolve_exact(times, never)
      @min = resolve_min(times, at_least, at_most, never)
      @max = at_most.nil? ? nil : validate_non_negative("at_most", at_most)
      validate_bounds
    end

    def method_name = @pattern.method_name
    def describe_call = @pattern.describe

    def failure_message(calls)
      matched = count_matching(calls)
      return nil if satisfied?(matched)

      "expected #{describe_call} #{describe_count}, got #{matched} #{pluralize_time(matched)}"
    end

    private

    def validate_option_combinations(times, at_least, at_most, never)
      validate_never_option(times, at_least, at_most) if never
      validate_times_option(at_least, at_most) unless times.nil?
      nil
    end

    def validate_never_option(times, at_least, at_most)
      raise ArgumentError, "cannot combine never: true with times:" unless times.nil?
      raise ArgumentError, "cannot combine never: true with at_least:" unless at_least.nil?
      raise ArgumentError, "cannot combine never: true with at_most:" unless at_most.nil?

      nil
    end

    def validate_times_option(at_least, at_most)
      raise ArgumentError, "cannot combine times: with at_least:" unless at_least.nil?
      raise ArgumentError, "cannot combine times: with at_most:" unless at_most.nil?

      nil
    end

    def resolve_exact(times, never)
      return 0 if never
      return nil if times.nil?

      validate_non_negative("times", times)
    end

    def resolve_min(times, at_least, at_most, never)
      return validate_non_negative("at_least", at_least) unless at_least.nil?
      return 1 if times.nil? && at_most.nil? && !never

      nil
    end

    def validate_non_negative(label, value)
      raise ArgumentError, "#{label} must be a non-negative Integer" unless value.is_a?(Integer)

      num = value.to_i # strict: allow validated Integer
      raise ArgumentError, "#{label} must be a non-negative Integer" if num < 0

      num
    end

    def validate_bounds
      return nil if @min.nil? || @max.nil?
      raise ArgumentError, "at_least (#{@min}) cannot exceed at_most (#{@max})" if @min > @max

      nil
    end

    def count_matching(calls)
      count = 0
      calls.each do |record|
        if record.is_a?(CallRecord) && @pattern.matches?(record.method_name, record.args, record.kwargs) # strict: allow boxed Array[CallRecord]
          count += 1
        end
      end
      count
    end

    def satisfied?(matched)
      return matched == @exact unless @exact.nil?
      return false if !@min.nil? && matched < @min
      return false if !@max.nil? && matched > @max

      true
    end

    def describe_count
      return "never (0 times)" if @exact == 0
      return "exactly #{@exact} #{pluralize_time(@exact)}" unless @exact.nil?

      describe_bounded_count
    end

    def describe_bounded_count
      return "between #{@min} and #{@max} times" if !@min.nil? && !@max.nil?
      return "at least #{@min} #{pluralize_time(@min)}" unless @min.nil?

      "at most #{@max} #{pluralize_time(@max)}"
    end

    def pluralize_time(count) = count == 1 ? "time" : "times"
  end
end
