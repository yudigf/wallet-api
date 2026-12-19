class Transfer < Transaction
  validates :source_wallet, presence: true
  validates :target_wallet, presence: true
  validate :source_and_target_must_differ
  validate :sufficient_source_balance

  private

  def source_and_target_must_differ
    return if source_wallet_id.blank? || target_wallet_id.blank?

    if source_wallet_id == target_wallet_id
      errors.add(:target_wallet_id, "must be different from source wallet")
    end
  end
end

