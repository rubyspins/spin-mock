require "spin_mock"

puts "version=#{SpinMock::VERSION}"
puts "init_count=#{SpinMock.init_count}"
puts "ascii=#{SpinMock.label("ruby")}"
puts "trimmed=#{SpinMock.label("  spinel  ")}"
puts "unicode=#{SpinMock.label("ルビー ruby")}"
puts "tags=#{SpinMock.join_tags(["ruby", "", "  ", "ルビー", nil, "native"])}"
puts "empty_tags=#{SpinMock.join_tags([])}"

begin
  SpinMock.label("   ")
  puts "blank_error=missed"
rescue ArgumentError => e
  puts "blank_error=#{e.message}"
end

begin
  SpinMock.label(nil)
  puts "nil_error=missed"
rescue ArgumentError => e
  puts "nil_error=#{e.message}"
end
