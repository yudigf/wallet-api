module Api
  module V1
    class WalletsController < BaseController
      # GET /api/v1/wallet
      def me
        wallet = current_user.wallet
        render_ok({
          wallet: serialize_wallet(wallet),
          transactions: wallet.transactions.map { |tx| serialize_transaction(tx) }
        })
      end

      # GET /api/v1/wallets/:id
      def show
        wallet = Wallet.includes(:walletable).find(params[:id])
        render_ok({
          wallet: serialize_wallet(wallet),
          transactions: wallet.transactions.map { |tx| serialize_transaction(tx) }
        })
      end
    end
  end
end
