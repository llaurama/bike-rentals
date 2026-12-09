require "tmpdir"
require "fileutils"
require "open3"

ROOT = File.expand_path("../../..", __dir__)
TYPES = File.join(ROOT, "shared/experiments/http_trials/types/Gemfile")
CASES = [
  # source, original, mutation, expected typed diagnostic, affected behavior test
  ["workflow.rb", "reservation_id:, plan_id:, extras:", "reservation_id:, extras:", "InsufficientKeywordArguments", "automatic_city_pickup"],
  ["controller.rb", "when \"approve\" then Pickup::Approve.new(reservation_id:, plan_id:, extras:)",
   "when \"approve\" then Pickup::Approve.new(reservation_id:, plan_id: plan_id.to_s, extras:)", "ArgumentTypeMismatch", nil],
  ["workflow.rb", "extras: KeepExtras.new", "extras: nil", "ArgumentTypeMismatch", "automatic_city_pickup"],
  ["workflow.rb", "Update.call(command)", "Update.call({ plan: command })", "ArgumentTypeMismatch", "automatic_city_pickup"],
  ["workflow.rb", "extras: KeepExtras.new", "extras: ReplaceExtras.new([])", nil, "automatic_city_pickup"],
  ["update.rb", "Plan.where(reservation_id: reservation.id).find(command.plan_id)", "Plan.find(command.plan_id)", nil, "another_reservation"],
  ["update.rb", 'raise Rejected, "Trail pickup needs a helmet" if plan.trail? && !plan.extras.exists?(kind: "helmet")',
   "# Helmet check removed for this trial.", nil, "approval_validates_post"],
  ["update.rb", "reservation.with_lock(requires_new: true) do", "begin",
   nil, "downstream_rejection"],
  ["payload.rb", 'quantity: integer(row.fetch("quantity"))', 'quantity: integer(row.fetch("quantity")).to_s',
   "ArgumentTypeMismatch", "controller_saves"]
].freeze

def substitute(path, old, new_text)
  source = File.read(path)
  raise "Expected one edit in #{path}" unless source.scan(old).one?
  File.write(path, source.sub(old) { new_text })
end

def typecheck(dir, diagnostic)
  output, status = Open3.capture2e({ "BUNDLE_GEMFILE" => TYPES }, "bundle", "exec", "steep", "check", "-j", "1", chdir: dir)
  if diagnostic
    raise output unless !status.success? && output.include?(diagnostic) && output.include?("1 problem")
  else
    raise output unless status.success? && output.include?("No type error")
  end
end

EXPECTED_FAILURE = [
  /ArgumentError:.*missing keyword.*plan_id/i, nil, /Pickup::InvalidInput/,
  /NoMethodError:.*reservation_id/, /automatic gear must survive/, /foreign plan must be refused/,
  /post-edit helmet rule/, /gear update must roll back/, /NoMethodError:.*positive/
].freeze

def run_case(dir, file, filter, failure)
  cmd = ["bin/rails", "test", File.join(dir, "checkout_test.rb"), "--seed", "42"]
  cmd.concat(["--name", "/#{filter}/"]) if filter
  output, status = Open3.capture2e({ "LAB_SLOT" => "81", "RAILS_ENV" => "test" }, *cmd, chdir: File.join(ROOT, "service"))
  summary = output[/^\d+ runs?, \d+ assertions?, \d+ failures?, \d+ errors?, \d+ skips?$/]
  count = filter ? 1 : 11
  valid = summary&.start_with?("#{count} runs, ") && if failure
    !status.success? && output.match?(failure) && summary.match?(/(1 failures?, 0 errors?|0 failures?, 1 errors?), 0 skips?$/)
  else
    status.success? && summary.end_with?("0 failures, 0 errors, 0 skips")
  end
  raise "#{file}: #{output}" unless valid && summary
  summary
end

Dir.mktmpdir("pickup-copy-", File.dirname(__dir__)) do |dir|
  copy = -> { FileUtils.cp_r(Dir.glob(File.join(__dir__, "*")), dir) }
  copy.call
  typecheck(dir, nil)
  puts "Original: #{run_case(dir, 'baseline', nil, nil)}"
  CASES.each_with_index do |(file, old, replacement, diagnostic, filter), i|
    copy.call
    substitute(File.join(dir, file), old, replacement)
    typecheck(dir, diagnostic)
    # Widen the input constructors and orchestrator argument for the loose control.
    sig = File.join(dir, "sig/pickup.rbs")
    substitute(sig, "def self.call: (Save | Approve) -> untyped", "def self.call: (untyped) -> untyped")
    source = File.read(sig)
    source = source.sub("(id: Integer?, kind: String, quantity: Integer)", "(**untyped)")
    File.write(sig, source.gsub("(reservation_id: Integer, plan_id: Integer, extras: extras)", "(**untyped)"))
    typecheck(dir, nil)
    # Rails' ID casting permits the numeric string in this particular request.
    runtime = run_case(dir, file, filter || "controller_saves", EXPECTED_FAILURE.fetch(i))
    puts "Case #{i + 1}: typed=#{diagnostic || 'pass'} loose=pass runtime=#{runtime}"
  end
end
