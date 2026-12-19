module Walletable
  extend ActiveSupport::Concern

  included do
    has_one :wallet, as: :walletable, dependent: :destroy
    after_create :create_wallet!

    delegate :balance, to: :wallet, allow_nil: true
  end
end

