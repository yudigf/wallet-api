module Api
  module V1
    class BaseController < ApplicationController
      before_action :authenticate_user!

      rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
      rescue_from ActiveRecord::RecordInvalid, with: :render_unprocessable_entity
      rescue_from ActionController::ParameterMissing, with: :render_bad_request

      private

      attr_reader :current_user

      def authenticate_user!
        token = extract_bearer_token
        @current_user = User.authenticate_by_token(token)

        return if @current_user

        render_error(
          code: "unauthorized",
          message: "Invalid or missing session token",
          status: :unauthorized
        )
      end

      def extract_bearer_token
        header = request.headers["Authorization"].to_s
        match = header.match(/\ABearer\s+(\S+)\z/i)
        match&.[](1)
      end

      def render_ok(data, status: :ok)
        render json: { status: "ok", data: data }, status: status
      end

      def render_error(code:, message:, status:, details: nil)
        payload = {
          status: "error",
          error: {
            code: code,
            message: message
          }
        }
        payload[:error][:details] = details if details.present?
        render json: payload, status: status
      end

      def render_not_found(exception)
        render_error(code: "not_found", message: exception.message, status: :not_found)
      end

      def render_unprocessable_entity(exception)
        render_error(
          code: "validation_error",
          message: "Validation failed",
          details: exception.record.errors.full_messages,
          status: :unprocessable_entity
        )
      end

      def render_bad_request(exception)
        render_error(code: "bad_request", message: exception.message, status: :bad_request)
      end

      def serialize_wallet(wallet)
        owner = wallet.walletable
        data = {
          id: wallet.id,
          owner_type: wallet.walletable_type,
          owner_id: wallet.walletable_id,
          owner_name: owner.name,
          balance: format_money(wallet.balance),
          created_at: wallet.created_at
        }
        data[:owner_symbol] = owner.symbol if owner.is_a?(Stock)
        data
      end

      def serialize_transaction(transaction)
        {
          id: transaction.id,
          type: transaction.type,
          amount: format_money(transaction.amount),
          source_wallet_id: transaction.source_wallet_id,
          target_wallet_id: transaction.target_wallet_id,
          created_at: transaction.created_at
        }
      end

      def format_money(amount)
        format("%.2f", amount.to_d)
      end
    end
  end
end
