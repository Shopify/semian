# frozen_string_literal: true

require "semian"
require "semian/net_http"
require_relative "../colors"

puts "> Starting example #{__FILE__}".blue.bold
puts
puts "> Initialize print Semian state changes".blue.bold
Semian.subscribe do |event, resource, scope, adapter|
  puts "[semian] adapter=#{adapter} scope=#{scope} event=#{event} " \
    "resource_name=#{resource.name} resource=#{resource}".gray
end

SEMIAN_PARAMETERS = {
  circuit_breaker: true,
  success_threshold: 3,
  error_threshold: 2,
  open_circuit_server_errors: true,
  error_timeout: 5,
  bulkhead: false,
}.freeze

puts "> Configure Circuit breaker for Net::HTTP".blue.bold
puts "  Setup single circuit breaker limited to httpbin.org".blue
puts "  and single port 80 (Integer).".blue
puts "  " + "Bulkhead is DISABLED.".blue.underline
Semian::NetHTTP.semian_configuration = proc do |host, port|
  puts "[semian/http] invoked config for host=#{host}(#{host.class}) port=#{port}(#{port.class})".gray

  if host == "httpbin.org" && port == 80
    puts "  [semian/http] set resource name httpbin_org".gray
    SEMIAN_PARAMETERS.merge(name: "httpbin_org")
  else
    puts "  [semian/http] skip semian initialization".gray
    nil
  end
end

success = URI("http://httpbin.org/status/200")
failure = URI("http://httpbin.org/status/500")

# Net::HTTP returns a response for a 500. Semian counts it as a failure
# because open_circuit_server_errors is enabled.
SEMIAN_PARAMETERS[:error_threshold].times do
  puts "> Request to #{failure}".magenta
  puts "  > Response status: #{Net::HTTP.get_response(failure).code}"
end
puts

resource = Semian["nethttp_httpbin_org"]
puts "> Circuit open: #{resource.open?}".blue
puts "> Try the healthy endpoint while the circuit is open".magenta
begin
  Net::HTTP.get_response(success)
rescue Net::CircuitOpenError => e
  puts "  > Request blocked: #{e.message}".brown
end
puts

puts "> Wait for the error timeout (#{SEMIAN_PARAMETERS[:error_timeout]} sec)".blue
sleep(SEMIAN_PARAMETERS[:error_timeout])
puts

puts "> Probe #{failure} after the timeout".magenta
puts "  > Response status: #{Net::HTTP.get_response(failure).code}"
puts "  > Circuit open again: #{resource.open?}".blue
puts

puts "> That's all Folks!".green
