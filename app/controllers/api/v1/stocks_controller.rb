module Api
  module V1
    class StocksController < BaseController
      rescue_from LatestStockPrice::InvalidArgumentError, with: :render_stock_bad_request
      rescue_from LatestStockPrice::ConfigurationError, with: :render_stock_unavailable
      rescue_from LatestStockPrice::RequestError, with: :render_stock_upstream_error
      rescue_from LatestStockPrice::InvalidResponseError, with: :render_stock_upstream_error

      # GET /api/v1/stocks/price?symbol=TCS
      def price
        data = LatestStockPrice.price(params[:symbol])
        render_ok({ stock: data })
      end

      # GET /api/v1/stocks/prices?symbols=TCS,INFY
      def prices
        data = LatestStockPrice.prices(params[:symbols])
        render_ok({ stocks: data })
      end

      # GET /api/v1/stocks/price_all
      def price_all
        data = LatestStockPrice.price_all
        render_ok({ stocks: data })
      end

      private

      def render_stock_bad_request(exception)
        render_error(code: "bad_request", message: exception.message, status: :bad_request)
      end

      def render_stock_unavailable(exception)
        render_error(code: "service_unavailable", message: exception.message, status: :service_unavailable)
      end

      def render_stock_upstream_error(exception)
        render_error(code: "upstream_error", message: exception.message, status: :bad_gateway)
      end
    end
  end
end

