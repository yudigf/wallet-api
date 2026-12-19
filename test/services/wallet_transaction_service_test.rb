require "test_helper"

class WalletTransactionServiceTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(name: "Alice", email: "alice@example.com", password: "password123")
    @team = Team.create!(name: "Finance")
    @stock = Stock.create!(symbol: "INFY", name: "Infosys")
  end

  test "credit, transfer, and debit execute atomically and maintain accurate ledger balances" do
    credit = WalletTransactionService.credit(target_wallet_id: @user.wallet.id, amount: 1000)
    assert_instance_of Credit, credit
    assert_equal BigDecimal("1000"), @user.balance

    transfer = WalletTransactionService.transfer(
      source_wallet_id: @user.wallet.id,
      target_wallet_id: @stock.wallet.id,
      amount: 400.50
    )
    assert_instance_of Transfer, transfer
    assert_equal BigDecimal("599.50"), @user.balance
    assert_equal BigDecimal("400.50"), @stock.balance

    debit = WalletTransactionService.debit(source_wallet_id: @stock.wallet.id, amount: 100.50)
    assert_instance_of Debit, debit
    assert_equal BigDecimal("300.00"), @stock.balance
  end

  test "raises RecordNotFound when wallet does not exist" do
    assert_raises(ActiveRecord::RecordNotFound) do
      WalletTransactionService.credit(target_wallet_id: 999_999, amount: 100)
    end
  end

  test "rolls back and leaves balances untouched on overdraft or invalid transfer" do
    WalletTransactionService.credit(target_wallet_id: @user.wallet.id, amount: 100)

    assert_no_difference "Transaction.count" do
      assert_raises(ActiveRecord::RecordInvalid) do
        WalletTransactionService.transfer(
          source_wallet_id: @user.wallet.id,
          target_wallet_id: @team.wallet.id,
          amount: 250
        )
      end
    end

    assert_equal BigDecimal("100"), @user.balance
    assert_equal BigDecimal("0"), @team.balance
  end

  test "acquires pessimistic row lock in ascending wallet ID order during transfer" do
    WalletTransactionService.credit(target_wallet_id: @team.wallet.id, amount: 500)

    sql_queries = []
    callback = ->(_name, _start, _finish, _id, payload) { sql_queries << payload[:sql] }

    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      WalletTransactionService.transfer(
        source_wallet_id: @team.wallet.id,
        target_wallet_id: @user.wallet.id,
        amount: 100
      )
    end

    lock_query = sql_queries.find { |sql| sql.include?("FOR UPDATE") && sql.include?('"wallets"') }
    assert_not_nil lock_query, "Expected a SELECT ... FOR UPDATE query on wallets"
    assert_match(/ORDER BY "wallets"\."id" ASC/i, lock_query)
  end
end

