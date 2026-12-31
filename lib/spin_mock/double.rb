# frozen_string_literal: true
# strict: true

require_relative "registry"
require_relative "reserved"

module SpinMock
  # Explicit injectable test double with stubs, expectations, and call recording.
  class Double
    attr_reader :double_name

    def initialize(label = "double", interface: nil)
      @double_name = label.to_s
      @state = MockState.new("Double(#{@double_name})", interface:)
    end

    def stub(method_name, with: nil, kwargs: nil, returns: UNSET, returns_sequence: nil, raises: nil, &)
      Reserved.check!(method_name) if instance_of?(Double)
      @state.add_stub(method_name, with:, kwargs:, returns:, returns_sequence:, raises:, &)
      self
    end

    def expect(
      method_name,
      with: nil,
      kwargs: nil,
      returns: UNSET,
      returns_sequence: nil,
      raises: nil,
      times: nil,
      at_least: nil,
      at_most: nil,
      never: false,
      &block
    )
      Reserved.check!(method_name) if instance_of?(Double)
      @state.add_expectation(method_name, with:, kwargs:, times:, at_least:, at_most:, never:)
      has_action = !returns.equal?(UNSET) || !returns_sequence.nil? || !raises.nil? || block_given?
      if has_action
        @state.add_stub(method_name, with:, kwargs:, returns:, returns_sequence:, raises:, &block)
      elsif !never
        @state.add_fallback(method_name, with:, kwargs:)
      end
      self
    end

    def calls(method_name = nil) = @state.calls(method_name)

    def received?(method_name, with: nil, kwargs: nil, times: nil) = @state.received?(method_name, with:, kwargs:, times:)

    def verify! = @state.verify!

    def reset!
      @state.reset!
      self
    end

    # Direct invocation entrypoint for static typed subclasses avoiding method_missing.
    def __spin_mock_invoke__(method_name, args = [], kwargs = {}, &)
      sym = method_name.to_s.to_sym # strict: allow Symbol or String method name
      @state.check_call!(sym, args, kwargs)
      rule = @state.find_stub(sym, args, kwargs)
      raise UnexpectedCallError, @state.refuse_call(sym, args, kwargs, @state.format_unexpected_call(sym, args, kwargs)) if rule.nil?

      @state.execute_and_record(sym, args, kwargs) { rule.execute(args, kwargs, &) }
    end

    def method_missing(method_name, *args, **kwargs, &) = __spin_mock_invoke__(method_name, args, kwargs, &)

    def respond_to_missing?(method_name, _include_private = false) = @state.knows_method?(method_name)

    def inspect = "#<SpinMock::Double #{@double_name}>"
  end
end
