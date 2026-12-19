module LatestStockPrice
  class Configuration
    DEFAULT_API_HOST = "latest-stock-price.p.rapidapi.com".freeze
    DEFAULT_OPEN_TIMEOUT = 5
    DEFAULT_READ_TIMEOUT = 10

    attr_accessor :api_key, :api_host, :base_url, :open_timeout, :read_timeout

    def initialize
      @api_key = ENV["RAPIDAPI_KEY"]
      @api_host = ENV.fetch("RAPIDAPI_HOST", DEFAULT_API_HOST)
      @base_url = "https://#{@api_host}"
      @open_timeout = DEFAULT_OPEN_TIMEOUT
      @read_timeout = DEFAULT_READ_TIMEOUT
    end
  end
end

