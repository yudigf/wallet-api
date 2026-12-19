puts "Seeding wallet_api database..."

alice = User.find_or_create_by!(email: "alice@example.com") do |u|
  u.name = "Alice Johnson"
  u.password = "password123"
end

bob = User.find_or_create_by!(email: "bob@example.com") do |u|
  u.name = "Bob Smith"
  u.password = "password123"
end

engineering = Team.find_or_create_by!(name: "Engineering Team")
finance = Team.find_or_create_by!(name: "Finance Team")

tcs = Stock.find_or_create_by!(symbol: "TCS") do |s|
  s.name = "Tata Consultancy Services"
end

infy = Stock.find_or_create_by!(symbol: "INFY") do |s|
  s.name = "Infosys Limited"
end

if Transaction.none?
  WalletTransactionService.credit(target_wallet_id: alice.wallet.id, amount: 10_000.00)
  WalletTransactionService.credit(target_wallet_id: bob.wallet.id, amount: 5_000.00)
  WalletTransactionService.credit(target_wallet_id: engineering.wallet.id, amount: 25_000.00)

  WalletTransactionService.transfer(
    source_wallet_id: alice.wallet.id,
    target_wallet_id: engineering.wallet.id,
    amount: 1_500.00
  )

  WalletTransactionService.transfer(
    source_wallet_id: alice.wallet.id,
    target_wallet_id: tcs.wallet.id,
    amount: 2_000.00
  )

  WalletTransactionService.debit(source_wallet_id: bob.wallet.id, amount: 500.00)
end

puts "Seed complete!"
puts "Demo login: email=alice@example.com | password=password123"
puts "Balances:"
puts "  User  Alice       (wallet ##{alice.wallet.id}): #{format('%.2f', alice.balance)}"
puts "  User  Bob         (wallet ##{bob.wallet.id}): #{format('%.2f', bob.balance)}"
puts "  Team  Engineering (wallet ##{engineering.wallet.id}): #{format('%.2f', engineering.balance)}"
puts "  Team  Finance     (wallet ##{finance.wallet.id}): #{format('%.2f', finance.balance)}"
puts "  Stock TCS         (wallet ##{tcs.wallet.id}): #{format('%.2f', tcs.balance)}"
puts "  Stock INFY        (wallet ##{infy.wallet.id}): #{format('%.2f', infy.balance)}"
