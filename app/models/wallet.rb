class Wallet < ApplicationRecord
  belongs_to :walletable, polymorphic: true

  has_many :incoming_transactions,
           class_name: "Transaction",
           foreign_key: :target_wallet_id,
           dependent: :restrict_with_exception,
           inverse_of: :target_wallet
  has_many :outgoing_transactions,
           class_name: "Transaction",
           foreign_key: :source_wallet_id,
           dependent: :restrict_with_exception,
           inverse_of: :source_wallet

  validates :walletable_id, uniqueness: { scope: :walletable_type }

  def balance
    incoming_transactions.sum(:amount) - outgoing_transactions.sum(:amount)
  end

  def transactions
    Transaction.where("source_wallet_id = :id OR target_wallet_id = :id", id: id)
               .order(created_at: :desc, id: :desc)
  end
end
