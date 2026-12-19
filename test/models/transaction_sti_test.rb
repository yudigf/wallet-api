require "test_helper"

class TransactionStiTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(name: "Alice", email: "alice@example.com", password: "password123")
    @team = Team.create!(name: "Engineering")
  end

  test "base Transaction requires a valid STI type and positive amount" do
    tx = Transaction.new(target_wallet: @user.wallet, amount: 100)
    assert_not tx.valid?
    assert_includes tx.errors[:type], "can't be blank"

    credit_zero = Credit.new(target_wallet: @user.wallet, amount: 0)
    assert_not credit_zero.valid?

    credit_negative = Credit.new(target_wallet: @user.wallet, amount: -50)
    assert_not credit_negative.valid?
  end

  test "Credit requires nil source_wallet and present target_wallet" do
    valid_credit = Credit.new(target_wallet: @user.wallet, amount: 500)
    assert valid_credit.valid?

    invalid_with_source = Credit.new(source_wallet: @team.wallet, target_wallet: @user.wallet, amount: 500)
    assert_not invalid_with_source.valid?
    assert_includes invalid_with_source.errors[:source_wallet_id], "must be blank"

    invalid_without_target = Credit.new(amount: 500)
    assert_not invalid_without_target.valid?
    assert_includes invalid_without_target.errors[:target_wallet], "can't be blank"
  end

  test "Debit requires nil target_wallet, present source_wallet, and sufficient balance" do
    Credit.create!(target_wallet: @user.wallet, amount: 200)

    valid_debit = Debit.new(source_wallet: @user.wallet, amount: 150)
    assert valid_debit.valid?

    overdraft = Debit.new(source_wallet: @user.wallet, amount: 250)
    assert_not overdraft.valid?
    assert_match(/exceeds available balance/, overdraft.errors[:amount].first)

    invalid_with_target = Debit.new(source_wallet: @user.wallet, target_wallet: @team.wallet, amount: 50)
    assert_not invalid_with_target.valid?
    assert_includes invalid_with_target.errors[:target_wallet_id], "must be blank"
  end

  test "Transfer requires distinct source and target wallets and sufficient balance" do
    Credit.create!(target_wallet: @user.wallet, amount: 300)

    valid_transfer = Transfer.new(source_wallet: @user.wallet, target_wallet: @team.wallet, amount: 100)
    assert valid_transfer.valid?

    same_wallet = Transfer.new(source_wallet: @user.wallet, target_wallet: @user.wallet, amount: 50)
    assert_not same_wallet.valid?
    assert_includes same_wallet.errors[:target_wallet_id], "must be different from source wallet"

    overdraft = Transfer.new(source_wallet: @user.wallet, target_wallet: @team.wallet, amount: 500)
    assert_not overdraft.valid?
    assert_match(/exceeds available balance/, overdraft.errors[:amount].first)
  end
end

