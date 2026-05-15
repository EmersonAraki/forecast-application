# frozen_string_literal: true

require "cgi"
require "uri"

unless CGI.respond_to?(:parse)
  def CGI.parse(query)
    URI.decode_www_form(query.to_s).group_by(&:first).transform_values { |values| values.map(&:last) }
  end
end

require "vcr"
require "webmock/rspec"

VCR.configure do |config|
  config.cassette_library_dir = Rails.root.join("spec/cassettes")
  config.hook_into :webmock
  config.configure_rspec_metadata!
  config.default_cassette_options = {
    match_requests_on: %i[method uri],
    record: :once
  }
  config.ignore_localhost = true
end

WebMock.disable_net_connect!(allow_localhost: true)
