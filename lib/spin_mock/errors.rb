# frozen_string_literal: true
# strict: true

module SpinMock
  # Base error class for SpinMock failures.
  class Error < StandardError
  end

  # Raised when a double or spy expectation is not satisfied.
  class ExpectationError < Error
  end

  # Raised when a double receives a call that has no matching stub or expectation.
  class UnexpectedCallError < ExpectationError
  end

  # Raised when a method violates an explicit SpinMock::Interface contract.
  class InterfaceError < Error
  end
end
