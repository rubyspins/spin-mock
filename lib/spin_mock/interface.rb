# frozen_string_literal: true
# strict: true

require_relative "errors"

module SpinMock
  # Explicit method contract enforced on doubles and spies without runtime class generation.
  class Interface
    attr_reader :method_names

    def initialize(method_names)
      raise ArgumentError, "interface requires at least one method name" unless method_names.is_a?(Array) && !method_names.empty?

      @method_names = normalize_names(method_names)
    end

    def allows?(method_name)
      @method_names.include?(method_name.to_s.to_sym) # strict: allow Symbol or String method name
    end

    def check_method!(method_name, label)
      sym = method_name.to_s.to_sym # strict: allow Symbol or String method name
      return sym if @method_names.include?(sym)

      raise InterfaceError, refusal(sym, label)
    end

    def refusal(method_name, label) = "#{label} does not declare :#{method_name} (allowed: #{@method_names.map { |name| ":#{name}" }.join(", ")})"

    def verify_target!(target, label)
      @method_names.each do |sym|
        next if target.respond_to?(sym) # strict: allow verifying arbitrary target collaborator

        raise InterfaceError, "#{label} target #{target.class} does not respond to :#{sym}" # strict: allow target class for diagnostics
      end
      nil
    end

    def double(name = "double") = Double.new(name, interface: self)

    def spy(target, name: nil) = Spy.new(target, name:, interface: self)

    private

    def normalize_names(raw)
      out = []
      raw.each do |item|
        sym = item.to_s.strip.to_sym # strict: allow Symbol or String method name
        raise ArgumentError, "method name must not be empty" if sym.empty?

        out << sym unless out.include?(sym)
      end
      out
    end
  end
end
