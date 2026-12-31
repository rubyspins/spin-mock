# SpinMock

Explicit test doubles, spies, argument matchers, and expectations for CRuby and Spinel — a replacement for `mocha` and `minitest-mock` without global monkey-patching.

## Install

```ruby
# Gemfile
gem "spin-mock"
```

```toml
# spin.toml
[dependencies]
spin-mock = { git = "https://github.com/rubyspins/spin-mock.git", ref = "v0.1.0" }
```

## Usage

```ruby
require "spin_mock"

mailer = SpinMock::Double.new("mailer")
mailer.stub(:deliver, returns: true)
mailer.expect(:deliver, with: ["a@example.com"], returns: :ok, times: 1)

service = SignupService.new(mailer: mailer)
service.call("a@example.com")

mailer.verify!
mailer.received?(:deliver, with: ["a@example.com"]) # => true
mailer.calls(:deliver).length                        # => 1
```

### Stubs, sequences, blocks, and errors

```ruby
clock = SpinMock::Double.new("clock")
clock.stub(:now) { Time.utc(2026, 12, 30) }
clock.stub(:next_id, returns_sequence: [1, 2, 3])
clock.stub(:fail_once, raises: RuntimeError.new("boom"))
```

### Argument matchers and call counts

```ruby
api = SpinMock.double("api")
api.expect(
  :request,
  with: ["POST", SpinMock.hash_including(role: "admin", age: SpinMock.kind_of(Integer))],
  kwargs: SpinMock.hash_including(retry: true),
  at_least: 1,
  at_most: 3,
  returns: :ok
)
api.expect(:delete_all, never: true)
```

A call that nothing allows raises `UnexpectedCallError`. `verify!` fails as well, so it is noticed when the code under test rescues errors. `expect` without `returns:` keeps the answer of an earlier `stub`, or answers nil.

Matchers: exact equality, `SpinMock.anything`, `SpinMock.kind_of(Class)`, `SpinMock.hash_including(...)`, `SpinMock.satisfying("desc") { |x| ... }`, and plain lambdas. They also work inside an Array or a Hash.

### Interfaces and spies

```ruby
MailerInterface = SpinMock.interface(:deliver, :ping)
mailer = MailerInterface.double("mailer") # raises SpinMock::InterfaceError on undeclared methods

spy = SpinMock::Spy.new(real_repo)     # or RepoInterface.spy(real_repo)
spy.find(1)
spy.received?(:find, with: [1])        # => true
```

For zero-`method_missing` strictly-typed doubles in `# strict: true` code, subclass `SpinMock::Double` and forward to `__spin_mock_invoke__`:

```ruby
class FakeMailer < SpinMock::Double
  def deliver(to) = __spin_mock_invoke__(:deliver, [to])
end
```

Methods that every object has, such as `send`, `then`, `display` or `hash`, never reach a stub, so stubbing one raises `ArgumentError`. Define it in a subclass as above. An interface checks names, not arguments.

## Spinel notes

Spinel refuses runtime `Class.new { define_method(...) }` closures capturing outer locals, so `SpinMock.interface(:deliver, :ping)` returns a concrete `SpinMock::Interface` value object rather than generating dynamic classes. Both `SpinMock::Double` and `SpinMock::Spy` compile directly on Spinel (including keyword arguments and blocks), and static subclasses using `__spin_mock_invoke__` avoid `method_missing` altogether.

Known problem in Spinel 2026.12.22.1: doubles fail with an undefined `execute_and_record` in a program that names `instance_variable_get` or a method like it.

## Not supported

`any_instance.stubs(...)`, runtime monkey-patching onto existing classes (`define_singleton_method` / `alias_method`), and global `Kernel`/`Object` helpers.

## Verify

```sh
./bin/verify --index
./bin/lint
./bin/strict
```
