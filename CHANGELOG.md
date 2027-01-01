# Changelog

## Unreleased

- The gem's files have no `# frozen_string_literal: true`: run Ruby with `--enable-frozen-string-literal` to freeze string literals, as Spinel does.

## 0.1.0

- Initial release: explicit test doubles (`SpinMock::Double`), delegating spies (`SpinMock::Spy`), and contract interfaces (`SpinMock.interface`) for CRuby and Spinel (`mocha` and `minitest-mock` equivalent).
- Stubbing with single values, sequential returns (`returns_sequence:`), computed blocks, and simulated exceptions (`raises:`).
- Argument matchers: exact values, `SpinMock.anything`, `SpinMock.kind_of`, `SpinMock.hash_including`, `SpinMock.satisfying`, predicate lambdas, and keyword argument matching (`kwargs:`).
- Call-count expectations (`times:`, `at_least:`, `at_most:`, `never:`) with failure diffs on `SpinMock::ExpectationError`. A call that nothing allows fails `verify!` too, even when it was rescued.
- Zero-`method_missing` static double subclass support via `__spin_mock_invoke__`.
