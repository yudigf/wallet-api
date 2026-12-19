class Transaction < ApplicationRecord
  VALID_TYPES = %w[Credit Debit Transfer].freeze

  belongs_to :source_wallet, class_name: "Wallet", optional: true, inverse_of: :outgoing_transactions
  belongs_to :target_wallet, class_name: "Wallet", optional: true, inverse_of: :incoming_transactions

  validates :type, presence: true, inclusion: { in: VALID_TYPES }
  validates :amount, presence: true, numericality: { greater_than: 0 }

  private

  def sufficient_source_balance
    return if source_wallet.blank? || amount.blank? || amount <= 0

    if source_wallet.balance < amount
      errors.add(:amount, "exceeds available balance (#{source_wallet.balance})")
    end
  end
end
