require "spin_mock"

puts "version=#{SpinMock::VERSION}"

def refusal
  yield
  "missed"
rescue StandardError => e
  "#{e.class}: #{e.message.lines.first.to_s.strip}"
end

class SignupService
  def initialize(mailer:) = @mailer = mailer

  def call(email) = @mailer.deliver(email)
end

class RealRepo
  def find(id, include_deleted: false) = "user:#{id}:#{include_deleted}"
  def transform(value) = yield(value * 2)
  def fail_hard = raise("db down")
end

class IncompleteMailer
  def deliver(to) = to
end

class StaticMailerDouble < SpinMock::Double
  def deliver(to) = __spin_mock_invoke__(:deliver, [to])
end

# 1. Double: stub, expect, service injection, verify!, received?, calls, reset!
mailer = SpinMock::Double.new("mailer")
mailer.stub(:deliver, returns: true)
mailer.expect(:deliver, with: ["a@example.com"], returns: :ok, times: 1)

service = SignupService.new(mailer:)
res = service.call("a@example.com")
puts "signup_res=#{res}"
puts "verify_ok=#{mailer.verify!}"
puts "received_exact=#{mailer.received?(:deliver, with: ["a@example.com"])}"
puts "received_wrong=#{mailer.received?(:deliver, with: ["b@example.com"])}"
puts "received_times_1=#{mailer.received?(:deliver, times: 1)}"
puts "calls_count=#{mailer.calls(:deliver).length}"
puts "call_desc=#{mailer.calls(:deliver)[0].describe}"

mailer.reset!
puts "after_reset_calls=#{mailer.calls.length}"
puts "after_reset_verify=#{mailer.verify!}"

# 2. Sequential returns, explicit Array return, nil return, computed blocks, and raises:
clock = SpinMock::Double.new("clock")
clock.stub(:now) { Time.utc(2026, 12, 30, 12, 0, 0) }
clock.stub(:add) { |a, b| a + b }
clock.stub(:tags, returns: %w[ruby spinel])
clock.stub(:nothing, returns: nil)
clock.stub(:next_id, returns_sequence: [10, 20, 30])
clock.stub(:fail_instance, raises: RuntimeError.new("boom"))
clock.stub(:fail_class, raises: ArgumentError)

puts "clock_now=#{clock.now.strftime("%Y-%m-%d")}"
puts "clock_add=#{clock.add(3, 4)}"
puts "clock_tags=#{clock.tags.join(",")}"
puts "clock_nothing=#{clock.nothing.inspect}"
puts "clock_seq=#{clock.next_id},#{clock.next_id},#{clock.next_id},#{clock.next_id}"
puts "clock_fail_inst=#{refusal { clock.fail_instance }}"
puts "clock_fail_cls=#{refusal { clock.fail_class }}"
puts "fail_recorded=#{clock.calls(:fail_instance)[0].raised_error.message}"

# 3. Domain method name `name` can be stubbed on Double without colliding
user_double = SpinMock.double("user")
user_double.stub(:name, returns: "Alice")
puts "domain_name=#{user_double.name} double_name=#{user_double.double_name}"

# 4. Argument matchers: anything, kind_of, hash_including (nested), lambda, satisfying, kwargs
api = SpinMock.double("api")
api.stub(:request, with: [SpinMock.anything, SpinMock.kind_of(Integer)], returns: "generic")
api.stub(
  :request,
  with: ["POST", SpinMock.hash_including(role: "admin", age: SpinMock.kind_of(Integer))],
  kwargs: SpinMock.hash_including(retry: true),
  returns: "admin-ok"
)
api.stub(:score, with: [->(n) { n >= 100 }], returns: "high")
api.stub(:even_check, with: [SpinMock.satisfying("even", &:even?)], returns: "even")

puts "match_generic=#{api.request("GET", 42)}"
puts "match_admin=#{api.request("POST", { role: "admin", age: 30, extra: 1 }, retry: true, timeout: 5)}"
puts "match_lambda=#{api.score(150)}"
puts "match_satisfying=#{api.even_check(8)}"
puts "match_unexpected=#{refusal { api.even_check(7) }}"

# 5. Call-count expectations: at_least, at_most, range, never, and failure diff formatting
counter = SpinMock.double("counter")
counter.expect(:tick, at_least: 2, at_most: 3, returns: :ok)
counter.expect(:explode, never: true)
counter.tick
counter.tick
puts "range_ok=#{counter.verify!}"

bad = SpinMock.double("bad")
bad.expect(:send_mail, with: ["alice@example.test"], times: 2, returns: true)
bad.stub(:send_mail, returns: false)
bad.send_mail("bob@example.test")
begin
  bad.verify!
  puts "bad_verify=missed"
rescue SpinMock::ExpectationError => e
  has_expected = e.message.include?('expected send_mail(["alice@example.test"]) exactly 2 times, got 0 times')
  has_actual = e.message.include?('send_mail("bob@example.test")')
  puts "bad_verify=expected:#{has_expected} actual:#{has_actual}"
end

never_broken = SpinMock.double("never_broken")
never_broken.stub(:drop_table, returns: :done)
never_broken.expect(:drop_table, never: true)
never_broken.drop_table
puts "never_failed=#{refusal { never_broken.verify! }.start_with?("SpinMock::ExpectationError:")}"

# 6. Explicit SpinMock.interface contract & static typed subclass (zero method_missing)
MailerInterface = SpinMock.interface(:deliver, :ping)
verified_mailer = MailerInterface.double("verified")
verified_mailer.stub(:deliver, returns: :sent)
verified_mailer.stub(:ping, returns: :pong)
puts "iface_calls=#{verified_mailer.deliver("x@y.z")},#{verified_mailer.ping}"
puts "iface_respond=#{verified_mailer.respond_to?(:deliver)},#{verified_mailer.respond_to?(:typo)}"
puts "iface_bad_stub=#{refusal { verified_mailer.stub(:typo, returns: 1) }}"
puts "iface_bad_call=#{refusal { verified_mailer.typo }}"

static_mailer = StaticMailerDouble.new("static")
static_mailer.expect(:deliver, with: ["static@example.test"], returns: :ok, times: 1)
puts "static_res=#{static_mailer.deliver("static@example.test")} verified=#{static_mailer.verify!}"

# 7. SpinMock::Spy wrapping a real collaborator (delegation, kwargs, blocks, errors, partial stub, interface)
real_repo = RealRepo.new
spy = SpinMock::Spy.new(real_repo)
puts "spy_find=#{spy.find(1)}"
puts "spy_kw=#{spy.find(2, include_deleted: true)}"
puts "spy_block=#{spy.transform(5) { |v| v + 1 }}"
puts "spy_err=#{refusal { spy.fail_hard }}"
puts "spy_received=#{spy.received?(:find, with: [1])},#{spy.received?(:find, with: [2], kwargs: { include_deleted: true })}"
puts "spy_ret=#{spy.calls(:find)[0].return_value} spy_exc=#{spy.calls(:fail_hard)[0].raised_error.message}"

spy.stub(:find, with: [99], returns: "stubbed:99")
spy.expect(:find, with: [99], times: 1)
puts "spy_partial=#{spy.find(99)} spy_verify=#{spy.verify!}"

RepoInterface = SpinMock.interface(:find, :transform)
iface_spy = RepoInterface.spy(real_repo)
puts "iface_spy=#{iface_spy.find(3)}"
puts "iface_spy_bad_call=#{refusal { iface_spy.fail_hard }}"
puts "iface_spy_incomplete=#{refusal { MailerInterface.spy(IncompleteMailer.new) }}"

# 8. Validation guards
puts "guard_iface_empty=#{refusal { SpinMock.interface }}"
puts "guard_times_neg=#{refusal { SpinMock.double.expect(:a, times: -1) }}"
puts "guard_bounds=#{refusal { SpinMock.double.expect(:a, at_least: 3, at_most: 1) }}"
puts "guard_never_times=#{refusal { SpinMock.double.expect(:a, never: true, times: 1) }}"
puts "guard_kind_of=#{refusal { SpinMock.kind_of("not-a-class") }}"
puts "guard_hash_inc=#{refusal { SpinMock.hash_including([1]) }}"
puts "guard_seq_empty=#{refusal { SpinMock.double.stub(:a, returns_sequence: []) }}"

# 9. A call that nothing allows fails verify!, even when the code under test rescues the error
def rescuing
  yield
rescue StandardError
  "rescued"
end

def failure(mock)
  mock.verify!
  "missed"
rescue SpinMock::ExpectationError => e
  e.message.lines.map(&:strip).join(" / ")
end

guarded = SpinMock.double("db")
guarded.expect(:drop, never: true)
puts "never_rescued=#{rescuing { guarded.drop(1) }} #{failure(guarded)}"
strict_iface = MailerInterface.double("iface")
puts "undeclared_rescued=#{rescuing { strict_iface.typo(2) }} #{failure(strict_iface)}"
guarded.reset!
puts "reset_forgets=#{guarded.verify!}"

# 10. An expectation without an answer keeps the stub's; NotImplementedError is recorded
kept = SpinMock.double("kept")
kept.stub(:go, returns: "value")
kept.expect(:go, times: 1)
kept.expect(:quiet)
kept.expect(:later, raises: NotImplementedError)
begin
  kept.later
rescue NotImplementedError => e
  puts "later=#{e.class}"
end
puts "expect_keeps_stub=#{kept.go} fallback=#{kept.quiet.inspect} verify=#{kept.verify!}"

# 11. Matchers inside arrays and hashes, a Proc as the argument itself, and a matcher that uses the double
nested = SpinMock.double("nested")
nested.stub(:list, with: [[1, SpinMock.anything]], returns: "list")
nested.stub(:opts, with: [{ a: SpinMock.kind_of(Integer) }], returns: "opts")
puts "nested=#{nested.list([1, 2])} #{nested.opts({ a: 5 })} #{refusal { nested.opts({ a: "x" }) }}"
asked = 0
callback = lambda do |_value|
  asked += 1
  false
end
nested.stub(:each_row, with: [callback], returns: "same proc")
puts "proc_argument=#{nested.each_row(callback)} asked=#{asked}"
nested.stub(:first_call, with: [SpinMock.satisfying("first") { |_v| nested.calls(:first_call).empty? }], returns: "first")
puts "matcher_uses_double=#{nested.first_call(1)}"

# 12. Methods that every object has can't be stubbed, unless a subclass defines them
class RequestDouble < SpinMock::Double
  def display = __spin_mock_invoke__(:display)
end
puts "reserved=#{refusal { SpinMock.double.stub(:then, returns: "later") }}"
puts "reserved_spy=#{refusal { SpinMock::Spy.new(real_repo).expect(:hash) }}"
shown = RequestDouble.new("request")
shown.stub(:display, returns: "shown")
puts "subclass=#{shown.display}"
puts "kernel_names=#{SpinMock.double.stub(:open, returns: "opened").open("x")}"
