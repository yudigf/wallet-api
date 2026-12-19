class Stock < ApplicationRecord
  include Walletable

  normalizes :symbol, with: ->(symbol) { symbol.strip.upcase }

  validates :symbol, presence: true, uniqueness: { case_sensitive: false }
  validates :name, presence: true
end
