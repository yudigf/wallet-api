require "test_helper"

class ApiV1FlowTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(name: "Alice", email: "alice@example.com", password: "password123")
    @team = Team.create!(name: "Engineering")
    @stock = Stock.create!(symbol: "TCS", name: "Tata Consultancy Services")
  end

  def login_headers
    post "/api/v1/login", params: { email: "alice@example.com", password: "password123" }, as: :json
    assert_response :ok
    token = JSON.parse(response.body).dig("data", "session_token")
    { "Authorization" => "Bearer #{token}" }
  end

  test "authentication lifecycle: login, access protected endpoint, logout" do
    # Protected route without token -> 401
    get "/api/v1/wallet"
    assert_response :unauthorized

    # Invalid credentials -> 401
    post "/api/v1/login", params: { email: "alice@example.com", password: "wrong" }, as: :json
    assert_response :unauthorized

    # Valid login -> 200 with session_token
    headers = login_headers

    get "/api/v1/wallet", headers: headers
    assert_response :ok
    body = JSON.parse(response.body)
    assert_equal "0.00", body.dig("data", "wallet", "balance")

    # Logout invalidates token
    delete "/api/v1/logout", headers: headers
    assert_response :ok

    get "/api/v1/wallet", headers: headers
    assert_response :unauthorized
  end

  test "full wallet transaction flow: credit, transfer, debit, wallet inspection, and errors" do
    headers = login_headers

    # Credit Alice's wallet
    post "/api/v1/transactions/credit",
         params: { target_wallet_id: @user.wallet.id, amount: 1000 },
         headers: headers,
         as: :json
    assert_response :created
    assert_equal "1000.00", JSON.parse(response.body).dig("data", "target_wallet_balance")

    # Transfer Alice -> Stock (TCS)
    post "/api/v1/transactions/transfer",
         params: { source_wallet_id: @user.wallet.id, target_wallet_id: @stock.wallet.id, amount: 350.50 },
         headers: headers,
         as: :json
    assert_response :created
    body = JSON.parse(response.body)
    assert_equal "649.50", body.dig("data", "source_wallet_balance")
    assert_equal "350.50", body.dig("data", "target_wallet_balance")

    # Debit from Alice
    post "/api/v1/transactions/debit",
         params: { source_wallet_id: @user.wallet.id, amount: 49.50 },
         headers: headers,
         as: :json
    assert_response :created
    assert_equal "600.00", JSON.parse(response.body).dig("data", "source_wallet_balance")

    # Overdraft returns 422
    post "/api/v1/transactions/debit",
         params: { source_wallet_id: @user.wallet.id, amount: 9999 },
         headers: headers,
         as: :json
    assert_response :unprocessable_entity
    assert_equal "validation_error", JSON.parse(response.body).dig("error", "code")

    # Inspect Stock wallet via GET /api/v1/wallets/:id
    get "/api/v1/wallets/#{@stock.wallet.id}", headers: headers
    assert_response :ok
    stock_body = JSON.parse(response.body)
    assert_equal "Stock", stock_body.dig("data", "wallet", "owner_type")
    assert_equal "TCS", stock_body.dig("data", "wallet", "owner_symbol")
    assert_equal "350.50", stock_body.dig("data", "wallet", "balance")

    # Unknown wallet returns 404
    get "/api/v1/wallets/999999", headers: headers
    assert_response :not_found
  end

  test "stocks endpoints proxy LatestStockPrice library with proper error handling" do
    headers = login_headers
    LatestStockPrice.configure { |c| c.api_key = "test-key" }

    fake_http = Object.new
    fake_http.define_singleton_method(:use_ssl=) { |_| }
    fake_http.define_singleton_method(:open_timeout=) { |_| }
    fake_http.define_singleton_method(:read_timeout=) { |_| }
    fake_http.define_singleton_method(:request) do |req|
      res = Net::HTTPOK.new("1.1", "200", "OK")
      data = case req.uri.query
             when "Identifier=TCS"
               [{ "symbol" => "TCS", "lastPrice" => 3850.5 }]
             when "Identifier=TCS%2CINFY"
               [{ "symbol" => "TCS", "lastPrice" => 3850.5 }, { "symbol" => "INFY", "lastPrice" => 1520.0 }]
             else
               [{ "symbol" => "TCS" }, { "symbol" => "INFY" }, { "symbol" => "HDFC" }]
             end
      res.instance_variable_set(:@body, data.to_json)
      res.instance_variable_set(:@read, true)
      res
    end

    original_new = Net::HTTP.method(:new)
    Net::HTTP.define_singleton_method(:new) { |*_args| fake_http }

    begin
      get "/api/v1/stocks/price", params: { symbol: "TCS" }, headers: headers
      assert_response :ok
      assert_equal "TCS", JSON.parse(response.body).dig("data", "stock", "symbol")

      get "/api/v1/stocks/prices", params: { symbols: "TCS,INFY" }, headers: headers
      assert_response :ok
      assert_equal 2, JSON.parse(response.body).dig("data", "stocks").size

      get "/api/v1/stocks/price_all", headers: headers
      assert_response :ok
      assert_equal 3, JSON.parse(response.body).dig("data", "stocks").size

      # Missing symbol -> 400
      get "/api/v1/stocks/price", headers: headers
      assert_response :bad_request

      # Missing API key -> 503
      LatestStockPrice.configure { |c| c.api_key = nil }
      get "/api/v1/stocks/price", params: { symbol: "TCS" }, headers: headers
      assert_response :service_unavailable
    ensure
      Net::HTTP.define_singleton_method(:new, original_new)
      LatestStockPrice.reset_configuration!
    end
  end
end

