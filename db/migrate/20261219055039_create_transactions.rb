class CreateTransactions < ActiveRecord::Migration[7.2]
  def change
    create_table :transactions do |t|
      t.string :type, null: false
      t.decimal :amount, precision: 15, scale: 2, null: false
      t.references :source_wallet, null: true, foreign_key: { to_table: :wallets }
      t.references :target_wallet, null: true, foreign_key: { to_table: :wallets }

      t.timestamps
    end
    add_index :transactions, :type

    # DB-level safety net that mirrors the STI model validations
    add_check_constraint :transactions, "amount > 0", name: "transactions_amount_positive"
    add_check_constraint :transactions, "type IN ('Credit', 'Debit', 'Transfer')", name: "transactions_type_valid"
    add_check_constraint :transactions, <<~SQL.squish, name: "transactions_wallets_by_type"
      (type = 'Credit'   AND source_wallet_id IS NULL     AND target_wallet_id IS NOT NULL) OR
      (type = 'Debit'    AND source_wallet_id IS NOT NULL AND target_wallet_id IS NULL) OR
      (type = 'Transfer' AND source_wallet_id IS NOT NULL AND target_wallet_id IS NOT NULL
                         AND source_wallet_id <> target_wallet_id)
    SQL
  end
end
