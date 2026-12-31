# frozen_string_literal: true
# strict: true

require_relative "registry"
require_relative "reserved"

module SpinMock
  # Spy wrapper that delegates to a real collaborator while recording calls and verifying expectations.
  class Spy
    def initialize(target, name: nil, interface: nil)
      @target = target
      label_name = name.nil? ? target.class.to_s : name.to_s # strict: allow inspecting target class for label
      @state = MockState.new("Spy(#{label_name})", interface:)
      @state.interface&.verify_target!(target, @state.label)
    end

    def __spin_mock_target__ = @target

    def stub(method_name, with: nil, kwargs: nil, returns: UNSET, returns_sequence: nil, raises: nil, &)
      Reserved.check!(method_name) if instance_of?(Spy)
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
      Reserved.check!(method_name) if instance_of?(Spy)
      @state.add_expectation(method_name, with:, kwargs:, times:, at_least:, at_most:, never:)
      has_action = !returns.equal?(UNSET) || !returns_sequence.nil? || !raises.nil? || block_given?
      @state.add_stub(method_name, with:, kwargs:, returns:, returns_sequence:, raises:, &block) if has_action
      self
    end

    def calls(method_name = nil) = @state.calls(method_name)

    def received?(method_name, with: nil, kwargs: nil, times: nil) = @state.received?(method_name, with:, kwargs:, times:)

    def verify! = @state.verify!

    def reset!
      @state.reset!
      self
    end

    # Direct invocation entrypoint for static typed spy wrappers avoiding method_missing.
    def __spin_mock_invoke__(method_name, args = [], kwargs = {}, &)
      sym = method_name.to_s.to_sym # strict: allow Symbol or String method name
      @state.check_call!(sym, args, kwargs)
      rule = @state.find_stub(sym, args, kwargs)
      @state.execute_and_record(sym, args, kwargs) do
        rule.nil? ? invoke_target(sym, args, kwargs, &) : rule.execute(args, kwargs, &)
      end
    end

    def method_missing(method_name, *args, **kwargs, &) = __spin_mock_invoke__(method_name, args, kwargs, &)

    def respond_to_missing?(method_name, include_private = false)
      return @state.interface.allows?(method_name) unless @state.interface.nil?

      @target.respond_to?(method_name, include_private) || @state.knows_method?(method_name) # strict: allow delegating respond_to? to wrapped target
    end

    def inspect = "#<SpinMock::Spy #{@state.label}>"

    private

    def invoke_target(sym, args, kwargs, &)
      if kwargs.empty?
        @target.public_send(sym, *args, &) # strict: allow delegating call to wrapped collaborator
      else
        @target.public_send(sym, *args, **kwargs, &) # strict: allow delegating call to wrapped collaborator
      end
    end
  end
end
