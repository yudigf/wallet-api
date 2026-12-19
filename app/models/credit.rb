class Credit < Transaction
  validates :source_wallet_id, absence: true
  validates :source_wallet, absence: true
  validates :target_wallet, presence: true
end

