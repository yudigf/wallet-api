module LatestStockPrice
  module Errors
    class Error < StandardError; end

    class ConfigurationError < Error; end

    class InvalidArgumentError < Error; end

    class InvalidResponseError < Error; end

    class RequestError < Error
      attr_reader :status_code, :body

      def initialize(message, status_code: nil, body: nil)
        @status_code = status_code
        @body = body
        super(message)
      end
    end
  end

  Error = Errors::Error
  ConfigurationError = Errors::ConfigurationError
  InvalidArgumentError = Errors::InvalidArgumentError
  InvalidResponseError = Errors::InvalidResponseError
  RequestError = Errors::RequestError
end

