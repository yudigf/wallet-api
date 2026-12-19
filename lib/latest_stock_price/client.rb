require "net/http"
require "uri"
require "json"

module LatestStockPrice
  class Client
    ENDPOINT_ANY = "/any".freeze

    def initialize(api_key: nil, api_host: nil, base_url: nil, open_timeout: nil, read_timeout: nil)
      config = LatestStockPrice.configuration
      @api_key = api_key || config.api_key
      @api_host = api_host || config.api_host
      @base_url = base_url || config.base_url
      @open_timeout = open_timeout || config.open_timeout
      @read_timeout = read_timeout || config.read_timeout
    end

    # Fetch latest price for a single stock symbol (e.g. "TCS")
    def price(symbol)
      normalized = symbol.to_s.strip.upcase
      raise InvalidArgumentError, "symbol must be provided" if normalized.empty?

      data = get(ENDPOINT_ANY, { "Identifier" => normalized })
      data.is_a?(Array) ? data.first : data
    end

    # Fetch latest prices for multiple stock symbols (Array or comma-separated String)
    def prices(symbols)
      list = Array(symbols)
             .flat_map { |s| s.to_s.split(",") }
             .map { |s| s.strip.upcase }
             .reject(&:empty?)
             .uniq

      raise InvalidArgumentError, "symbols must contain at least one symbol" if list.empty?

      get(ENDPOINT_ANY, { "Identifier" => list.join(",") })
    end

    # Fetch latest prices for all stocks
    def price_all
      get(ENDPOINT_ANY)
    end

    private

    def get(path, query = {})
      validate_api_key!

      uri = build_uri(path, query)
      request = Net::HTTP::Get.new(uri)
      request["X-RapidAPI-Key"] = @api_key
      request["X-RapidAPI-Host"] = @api_host
      request["Accept"] = "application/json"

      response = perform_request(uri, request)
      parse_response(response)
    end

    def validate_api_key!
      return unless @api_key.nil? || @api_key.to_s.strip.empty?

      raise ConfigurationError, "RAPIDAPI_KEY is not configured"
    end

    def build_uri(path, query)
      uri = URI.parse("#{@base_url}#{path}")
      uri.query = URI.encode_www_form(query) if query.any?
      uri
    end

    def perform_request(uri, request)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = (uri.scheme == "https")
      http.open_timeout = @open_timeout
      http.read_timeout = @read_timeout
      http.request(request)
    rescue StandardError => e
      raise RequestError.new("HTTP request failed: #{e.message}")
    end

    def parse_response(response)
      code = response.code.to_i
      unless code.between?(200, 299)
        raise RequestError.new(
          "RapidAPI responded with HTTP #{code}",
          status_code: code,
          body: response.body
        )
      end

      JSON.parse(response.body)
    rescue JSON::ParserError => e
      raise InvalidResponseError, "Invalid JSON response: #{e.message}"
    end
  end
end

