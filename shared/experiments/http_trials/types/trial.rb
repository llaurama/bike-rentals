require "fileutils"
require "tmpdir"
require "open3"

Dir.mktmpdir do |work|
  FileUtils.cp(File.join(__dir__, "label.rb"), work)
  FileUtils.cp(File.join(__dir__, "Steepfile"), work)
  Dir.chdir(work) do
    system("ruby", File.join(__dir__, "generate.rb"), File.expand_path("../../insurance/openapi.yml", __dir__), exception: true)
    check = %w[bundle exec steep check -j 1]
    puts "Guarded caller"
    system(*check, exception: true)
    path = "label.rb"
    guarded = File.read(path)
    broken = guarded.sub('    return "Unknown" if cents.nil?', "")
    raise "Missing guard" if guarded == broken
    File.write(path, broken)
    puts "Removed guard"
    output, status = Open3.capture2e(*check)
    puts output
    abort "Expected one nil receiver error" unless !status.success? && output.include?("div") && output.include?("nil") && output.include?("1 problem")
  end
end
