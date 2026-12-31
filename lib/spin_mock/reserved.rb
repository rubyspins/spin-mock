# frozen_string_literal: true
# strict: true

module SpinMock
  # Methods that every object has already, or a double needs itself. A call to one never reaches
  # a stub, so stubbing it would do nothing without a word.
  module Reserved
    NAMES = %w[
      class clone display dup extend freeze frozen? hash inspect is_a? itself nil? object_id public_send respond_to? send tap then to_s
      calls expect received? reset! stub verify!
    ].freeze

    def self.check!(method_name)
      return nil unless NAMES.include?(method_name.to_s) # strict: allow Symbol or String method name

      raise ArgumentError, "#{method_name} is a method of every double, so a stub would never be called: " \
                           "define it in a subclass with __spin_mock_invoke__"
    end
  end
end
