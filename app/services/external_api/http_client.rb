# frozen_string_literal: true

require "net/http"

module ExternalApi
  class HttpClient
    OPEN_TIMEOUT = 5
    READ_TIMEOUT = 5
    NETWORK_ERRORS = [
      Net::OpenTimeout,
      Net::ReadTimeout,
      SocketError,
      SystemCallError
    ].freeze

    def self.get(uri:, headers: {}, error_class: ExternalApi::Error, request_failed_message:)
      new(
        uri: uri,
        headers: headers,
        error_class: error_class,
        request_failed_message: request_failed_message
      ).get
    end

    def initialize(uri:, headers:, error_class:, request_failed_message:)
      @uri = uri
      @headers = headers
      @error_class = error_class
      @request_failed_message = request_failed_message
    end

    def get
      Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) do |http|
        http.request(request)
      end
    rescue *NETWORK_ERRORS => error
      raise error_class, request_failed_message.call(error)
    end

    private

    attr_reader :uri, :headers, :error_class, :request_failed_message

    def request
      Net::HTTP::Get.new(uri).tap do |request|
        headers.each { |name, value| request[name] = value }
      end
    end
  end
end
