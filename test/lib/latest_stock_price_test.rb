require "test_helper"

class LatestStockPriceTest < ActiveSupport::TestCase
  setup do
    LatestStockPrice.reset_configuration!
    LatestStockPrice.configure do |config|
      config.api_key = "test-rapidapi-key"
      config.api_host = "latest-stock-price.p.rapidapi.com"
    end
  end

  teardown do
    LatestStockPrice.reset_configuration!
  end

  def with_mocked_http(status_code:, body:)
    captured_request = nil

    fake_http = Object.new
    fake_http.define_singleton_method(:use_ssl=) { |_| }
    fake_http.define_singleton_method(:open_timeout=) { |_| }
    fake_http.define_singleton_method(:read_timeout=) { |_| }
    fake_http.define_singleton_method(:request) do |req|
      captured_request = req
      res = Net::HTTPResponse::CODE_TO_OBJ[status_code.to_s].new("1.1", status_code.to_s, "")
      res.instance_variable_set(:@body, body)
      res.instance_variable_set(:@read, true)
      res
    end

    original_new = Net::HTTP.method(:new)
    Net::HTTP.define_singleton_method(:new) { |*_args| fake_http }

    yield -> { captured_request }
  ensure
    Net::HTTP.define_singleton_method(:new, original_new)
  end

  test "exposes gem version" do
    assert_equal "0.1.0", LatestStockPrice::VERSION
  end

  test "price fetches a single stock with RapidAPI headers" do
    payload = [ { "symbol" => "TCS", "lastPrice" => 3850.5 } ].to_json

    with_mocked_http(status_code: 200, body: payload) do |get_req|
      result = LatestStockPrice.price("tcs")
      req = get_req.call

      assert_equal "TCS", result["symbol"]
      assert_equal 3850.5, result["lastPrice"]
      assert_equal "/any", req.uri.path
      assert_equal "Identifier=TCS", req.uri.query
      assert_equal "test-rapidapi-key", req["X-RapidAPI-Key"]
      assert_equal "latest-stock-price.p.rapidapi.com", req["X-RapidAPI-Host"]
    end
  end

  test "prices accepts array or comma-separated string" do
    payload = [
      { "symbol" => "TCS", "lastPrice" => 3850.5 },
      { "symbol" => "INFY", "lastPrice" => 1520.0 }
    ].to_json

    with_mocked_http(status_code: 200, body: payload) do |get_req|
      result = LatestStockPrice.prices("tcs, infy")
      assert_equal 2, result.size
      assert_equal "Identifier=TCS%2CINFY", get_req.call.uri.query
    end

    with_mocked_http(status_code: 200, body: payload) do |get_req|
      result = LatestStockPrice.prices([ "TCS", "INFY" ])
      assert_equal 2, result.size
      assert_equal "Identifier=TCS%2CINFY", get_req.call.uri.query
    end
  end

  test "price_all fetches all stocks without query params" do
    payload = [ { "symbol" => "TCS" }, { "symbol" => "INFY" }, { "symbol" => "HDFC" } ].to_json

    with_mocked_http(status_code: 200, body: payload) do |get_req|
      result = LatestStockPrice.price_all
      assert_equal 3, result.size
      assert_equal "/any", get_req.call.uri.path
      assert_nil get_req.call.uri.query
    end
  end

  test "raises ConfigurationError when RAPIDAPI_KEY is missing" do
    LatestStockPrice.configure { |c| c.api_key = nil }

    assert_raises(LatestStockPrice::ConfigurationError) do
      LatestStockPrice.price("TCS")
    end
  end

  test "raises InvalidArgumentError when symbol or symbols is blank" do
    assert_raises(LatestStockPrice::InvalidArgumentError) { LatestStockPrice.price("  ") }
    assert_raises(LatestStockPrice::InvalidArgumentError) { LatestStockPrice.prices([]) }
  end

  test "raises RequestError on non-2xx HTTP status" do
    with_mocked_http(status_code: 429, body: '{"message":"Too many requests"}') do |_|
      err = assert_raises(LatestStockPrice::RequestError) { LatestStockPrice.price("TCS") }
      assert_equal 429, err.status_code
    end
  end

  test "raises InvalidResponseError on malformed JSON" do
    with_mocked_http(status_code: 200, body: "not-valid-json") do |_|
      assert_raises(LatestStockPrice::InvalidResponseError) { LatestStockPrice.price_all }
    end
  end
end
