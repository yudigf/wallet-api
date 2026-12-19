class WalletTransactionService
  class << self
    def credit(target_wallet_id:, amount:)
      ActiveRecord::Base.transaction do
        wallets = lock_wallets([ target_wallet_id ])
        target_wallet = fetch_wallet(wallets, target_wallet_id, "Target wallet")

        Credit.create!(target_wallet: target_wallet, amount: amount)
      end
    end

    def debit(source_wallet_id:, amount:)
      ActiveRecord::Base.transaction do
        wallets = lock_wallets([ source_wallet_id ])
        source_wallet = fetch_wallet(wallets, source_wallet_id, "Source wallet")

        Debit.create!(source_wallet: source_wallet, amount: amount)
      end
    end

    def transfer(source_wallet_id:, target_wallet_id:, amount:)
      ActiveRecord::Base.transaction do
        wallets = lock_wallets([ source_wallet_id, target_wallet_id ])
        source_wallet = fetch_wallet(wallets, source_wallet_id, "Source wallet")
        target_wallet = fetch_wallet(wallets, target_wallet_id, "Target wallet")

        Transfer.create!(
          source_wallet: source_wallet,
          target_wallet: target_wallet,
          amount: amount
        )
      end
    end

    private

    # Lock wallets in ascending ID order to prevent deadlocks and double-spending race conditions.
    def lock_wallets(ids)
      normalized_ids = ids.reject(&:blank?).map(&:to_i).uniq.sort
      return {} if normalized_ids.empty?

      Wallet.where(id: normalized_ids).order(:id).lock.index_by(&:id)
    end

    def fetch_wallet(wallets, wallet_id, label)
      return nil if wallet_id.blank?

      wallets.fetch(wallet_id.to_i) do
        raise ActiveRecord::RecordNotFound, "#{label} with id=#{wallet_id} not found"
      end
    end
  end
end
