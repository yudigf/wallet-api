module Api
  module V1
    class TransactionsController < BaseController
      # POST /api/v1/transactions/credit
      def credit
        tx = WalletTransactionService.credit(
          target_wallet_id: params[:target_wallet_id],
          amount: params[:amount]
        )

        render_ok(
          {
            transaction: serialize_transaction(tx),
            target_wallet_balance: format_money(tx.target_wallet.balance)
          },
          status: :created
        )
      end

      # POST /api/v1/transactions/debit
      def debit
        tx = WalletTransactionService.debit(
          source_wallet_id: params[:source_wallet_id],
          amount: params[:amount]
        )

        render_ok(
          {
            transaction: serialize_transaction(tx),
            source_wallet_balance: format_money(tx.source_wallet.balance)
          },
          status: :created
        )
      end

      # POST /api/v1/transactions/transfer
      def transfer
        tx = WalletTransactionService.transfer(
          source_wallet_id: params[:source_wallet_id],
          target_wallet_id: params[:target_wallet_id],
          amount: params[:amount]
        )

        render_ok(
          {
            transaction: serialize_transaction(tx),
            source_wallet_balance: format_money(tx.source_wallet.balance),
            target_wallet_balance: format_money(tx.target_wallet.balance)
          },
          status: :created
        )
      end
    end
  end
end

