require "test_helper"

class WalletableAndWalletTest < ActiveSupport::TestCase
  test "User, Team, and Stock automatically create a polymorphic wallet with zero balance" do
    user = User.create!(name: "Alice", email: "alice@example.com", password: "password123")
    team = Team.create!(name: "Core Team")
    stock = Stock.create!(symbol: "tcs", name: "Tata Consultancy Services")

    assert_not_nil user.wallet
    assert_not_nil team.wallet
    assert_not_nil stock.wallet

    assert_equal "User", user.wallet.walletable_type
    assert_equal "Team", team.wallet.walletable_type
    assert_equal "Stock", stock.wallet.walletable_type
    assert_equal "TCS", stock.symbol

    assert_equal BigDecimal("0"), user.balance
    assert_equal BigDecimal("0"), team.balance
    assert_equal BigDecimal("0"), stock.balance
  end

  test "Wallet balance is calculated dynamically from incoming minus outgoing transactions" do
    user = User.create!(name: "Alice", email: "alice@example.com", password: "password123")
    team = Team.create!(name: "Engineering")

    Credit.create!(target_wallet: user.wallet, amount: 1000.50)
    Transfer.create!(source_wallet: user.wallet, target_wallet: team.wallet, amount: 250.25)
    Debit.create!(source_wallet: user.wallet, amount: 100.00)

    assert_equal BigDecimal("650.25"), user.wallet.balance
    assert_equal BigDecimal("650.25"), user.balance
    assert_equal BigDecimal("250.25"), team.balance
  end

  test "Wallet enforces unique polymorphic ownership" do
    team = Team.create!(name: "Ops")
    duplicate = Wallet.new(walletable: team)

    assert_not duplicate.valid?
    assert_includes duplicate.errors[:walletable_id], "has already been taken"
  end

  test "User custom PBKDF2 authentication and session token lifecycle" do
    user = User.create!(name: "Bob", email: "  BOB@Example.COM ", password: "my_secret_password")

    assert_equal "bob@example.com", user.email
    assert user.password_digest.start_with?("pbkdf2_sha256$")
    assert user.authenticate("my_secret_password")
    assert_not user.authenticate("wrong_password")
    assert_not user.authenticate("")

    token = user.generate_session_token!
    assert_equal 64, token.length
    assert_equal user, User.authenticate_by_token(token)
    assert_nil User.authenticate_by_token("invalid_token")

    user.invalidate_session_token!
    assert_nil user.reload.session_token
    assert_nil User.authenticate_by_token(token)
  end
end

