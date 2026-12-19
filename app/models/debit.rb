class Debit < Transaction
  validates :target_wallet_id, absence: true
  validates :target_wallet, absence: true
  validates :source_wallet, presence: true
  validate :sufficient_source_balance
end

