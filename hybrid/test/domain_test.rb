require_relative "test_helper"
Dir[File.expand_path("../../shared/test/cases/*_test.rb", __dir__)].sort.each { |file| require file }
