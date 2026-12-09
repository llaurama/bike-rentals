require "tmpdir"
require "fileutils"
require "open3"

ROOT = File.expand_path("../../..", __dir__)
STEEP_ENV = { "BUNDLE_GEMFILE" => File.join(ROOT, "shared/experiments/http_trials/types/Gemfile") }
RAILS_ENV = { "LAB_SLOT" => "81", "RAILS_ENV" => "test" }

def check_types(dir, expected = nil)
  out, status = Open3.capture2e(STEEP_ENV, "bundle", "exec", "steep", "check", "-j", "1", chdir: dir)
  ok = expected ? !status.success? && out.include?(expected) && out.include?("1 problem") : status.success? && out.include?("No type error")
  raise out unless ok
end

def check_checkout(dir, name: nil, failure: nil)
  args = ["bin/rails", "test", File.join(dir, "outcome_test.rb"), "--seed", "42"]
  args.concat(["--name", "/#{name}/"]) if name
  out, status = Open3.capture2e(RAILS_ENV, *args, chdir: File.join(ROOT, "service"))
  expected = failure ? /1 runs?, \d+ assertions?, 1 failures?, 0 errors?, 0 skips?/ : /5 runs, \d+ assertions, 0 failures, 0 errors, 0 skips/
  raise out unless status.success? == failure.nil? && out.match?(expected) && (!failure || out.include?(failure))
end

Dir.mktmpdir("result-probe-", File.dirname(__dir__)) do |dir|
  copy = -> { FileUtils.cp_r(Dir.glob(File.join(__dir__, "*")), dir) }
  copy.call
  check_types(dir)
  check_checkout(dir)
  puts "Baseline: typed producer and both callers pass; five Rails tests pass."

  # Contrast with the existing ServiceResult using a pickup-specific signature
  # for its nullable value and ordinary boolean predicate.
  File.write(File.join(dir, "sig/single.rbs"), <<~RBS)
    class ServiceResult < Data
      attr_reader value: Integer?
      def success?: () -> bool
    end
    class SingleResultCaller
      def self.plan_id: (ServiceResult) -> Integer
    end
  RBS
  File.open(File.join(dir, "callers.rb"), "a") do |file|
    file.write(<<~CODE)
      class SingleResultCaller
        def self.plan_id(result)
          raise "Pickup failed" unless result.success?
          result.value
        end
      end
    CODE
  end
  check_types(dir, "Ruby::MethodBodyTypeMismatch")
  puts "Single Data record: a plain boolean success? leaves the value typed as Integer or nil."

  controller_branch = File.read(File.join(__dir__, "callers.rb"))[/^    result = PickupResult.call\(decode\).*?(?=^  rescue)/m] or raise "Missing controller branch"
  [
    ["wrong success value", "outcome.rb", "Success.new(plan.id)", "Success.new(plan.id.to_s)", "Ruby::MethodBodyTypeMismatch"],
    ["unknown refusal code", "outcome.rb", "Failure.new(:rejected)", "Failure.new(:rejectd)", "Ruby::ArgumentTypeMismatch"],
    ["read value before narrowing", "callers.rb", "    case result\n    when PickupResult::Success then result.value",
     "    result.value\n    case result\n    when PickupResult::Success then result.value", "Ruby::NoMethod"],
    ["discard controller result", "callers.rb", controller_branch, "    PickupResult.call(decode)\n    head :no_content\n", nil],
    ["return wrong allowed code", "outcome.rb", "Failure.new(:rejected)", "Failure.new(:not_found)", nil]
  ].each do |label, filename, original, mutation, diagnostic|
    copy.call
    path = File.join(dir, filename)
    source = File.read(path)
    raise "Ambiguous mutation: #{label}" unless source.scan(original).one?
    File.write(path, source.sub(original) { mutation })
    check_types(dir, diagnostic)
    if diagnostic
      puts "#{label}: #{diagnostic}"
    else
      check_checkout(dir, name: "desk_reports_rejection", failure: "desk must report rejection")
      puts "#{label}: passes Steep; HTTP business test detects the wrong status."
    end
  end

  # Return the same Failure from inside with_lock. The HTTP status still
  # matches, but Active Record sees normal completion and keeps the deletion.
  copy.call
  def change(path, before, after)
    body = File.read(path)
    raise "Invalid transaction probe" unless body.scan(before).one?
    File.write(path, body.sub(before) { after })
  end
  local_update = File.join(dir, "transaction_update.rb")
  FileUtils.cp(File.join(__dir__, "../pickup/update.rb"), local_update)
  change(local_update, 'raise Rejected, "Trail pickup needs a helmet" if',
         'next PickupResult::Failure.new(:rejected) if')
  change(File.join(dir, "outcome_test.rb"), 'require_relative "../pickup/update"', 'require_relative "transaction_update"')
  change(File.join(dir, "outcome.rb"), "    Success.new(plan.id)", "    return plan if plan.is_a?(Failure)\n    Success.new(plan.id)")
  change(File.join(dir, "sig/pickup.rbs"), "(Save | Approve) -> Plan", "(Save | Approve) -> (Plan | PickupResult::Failure)")
  check_types(dir)
  check_checkout(dir, name: "desk_reports_rejection", failure: "rejected edit must preserve gear")
  puts "Failure inside transaction: passes Steep; desk returns 422; database test detects lost gear."
end
