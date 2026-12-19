# Wallet API (`wallet_api`)

Internal Wallet Transactional System built with **Ruby on Rails 7.2 (API-only)** and **PostgreSQL**.

## Architecture Highlights

1. **Polymorphic Generic Wallet (`Walletable` Concern):**
   - Any entity (`User`, `Team`, `Stock`, or future models) includes `Walletable` (`app/models/concerns/walletable.rb`), which defines `has_one :wallet, as: :walletable, dependent: :destroy`, auto-creates a wallet on `after_create`, and delegates `#balance` to the wallet.
2. **Ledger-Based Dynamic Balance (No Stored `balance` Column):**
   - `Wallet#balance` is calculated directly from transaction records: `incoming_transactions.sum(:amount) - outgoing_transactions.sum(:amount)`.
3. **Single Table Inheritance (STI) & ACID Compliance:**
   - `Transaction` (parent) → `Credit` (`source_wallet = nil`), `Debit` (`target_wallet = nil`), `Transfer` (distinct `source_wallet` & `target_wallet`).
   - Enforced at both the ActiveRecord validation layer and PostgreSQL `CHECK` constraints.
   - Executed via `WalletTransactionService` (`app/services/wallet_transaction_service.rb`) wrapped in `ActiveRecord::Base.transaction` with **ordered pessimistic locking** (`Wallet.where(id: ids.sort).order(:id).lock`) to prevent race conditions (double-spending) and deadlocks.
4. **Zero-Gem Custom Authentication:**
   - Implemented using Ruby stdlib (`OpenSSL::PKCS5.pbkdf2_hmac`, `ActiveSupport::SecurityUtils.secure_compare`, `SecureRandom.hex`).
   - Session tokens are stored in `users.session_token` and sent via `Authorization: Bearer <session_token>`.
5. **Gem-Style `LatestStockPrice` Library (`lib/latest_stock_price`):**
   - Pure `Net::HTTP` client (no HTTParty/Faraday) exposing `LatestStockPrice.price(symbol)`, `LatestStockPrice.prices(symbols)`, and `LatestStockPrice.price_all` against RapidAPI (`latest-stock-price.p.rapidapi.com`) using `ENV['RAPIDAPI_KEY']`.

---

## Entity Relationship Diagram (ERD)

```mermaid
erDiagram
    USERS {
        bigint id PK
        string name
        string email UK
        string password_digest
        string session_token UK
        datetime created_at
        datetime updated_at
    }

    TEAMS {
        bigint id PK
        string name
        datetime created_at
        datetime updated_at
    }

    STOCKS {
        bigint id PK
        string symbol UK
        string name
        datetime created_at
        datetime updated_at
    }

    WALLETS {
        bigint id PK
        string walletable_type UK
        bigint walletable_id UK
        datetime created_at
        datetime updated_at
    }

    TRANSACTIONS {
        bigint id PK
        string type "STI: Credit | Debit | Transfer"
        decimal amount "precision 15, scale 2"
        bigint source_wallet_id FK "nullable (nil for Credit)"
        bigint target_wallet_id FK "nullable (nil for Debit)"
        datetime created_at
        datetime updated_at
    }

    USERS ||--|| WALLETS : "has_one (polymorphic)"
    TEAMS ||--|| WALLETS : "has_one (polymorphic)"
    STOCKS ||--|| WALLETS : "has_one (polymorphic)"
    WALLETS ||--o{ TRANSACTIONS : "source_wallet (outgoing)"
    WALLETS ||--o{ TRANSACTIONS : "target_wallet (incoming)"
```

---

## Setup & Running Locally

### Prerequisites
- Ruby `3.3.0`
- Rails `7.2.x`
- PostgreSQL `16` (or Docker)

### 1. Database Configuration
By default, `config/database.yml` reads `DB_HOST`, `DB_PORT`, `DB_USERNAME`, and `DB_PASSWORD` (defaulting to `localhost:5433`, user `wallet`, password `wallet_password`).

To run PostgreSQL via Docker:
```bash
docker run -d --name wallet_api_postgres \
  -e POSTGRES_USER=wallet \
  -e POSTGRES_PASSWORD=wallet_password \
  -p 5433:5432 \
  -v wallet_api_pgdata:/var/lib/postgresql/data \
  postgres:16-alpine
```

### 2. Install Dependencies, Migrate & Seed
```bash
bundle install
bin/rails db:create db:migrate db:seed
```

Seeded demo accounts:
- `alice@example.com` / `password123`
- `bob@example.com` / `password123`

### 3. Configure RapidAPI Key (for Stock Endpoints)
See `.env.example` for all supported environment variables, then export your key:
```bash
export RAPIDAPI_KEY="your_rapidapi_key_here"
```

### 4. Start Server
```bash
bin/rails server
```

### 5. Run Automated Tests
```bash
bin/rails test
```

---

## API Contract

All endpoints marked **Auth** require the header:
```
Authorization: Bearer <session_token>
```

| Method | Endpoint | Auth | Payload / Query | Description |
|---|---|---|---|---|
| `POST` | `/api/v1/login` | Public | `{ "email", "password" }` | Authenticate user and return `session_token` |
| `DELETE` | `/api/v1/logout` | Auth | `-` | Invalidate active `session_token` |
| `GET` | `/api/v1/wallet` | Auth | `-` | Get authenticated user's wallet balance & transaction history |
| `GET` | `/api/v1/wallets/:id` | Auth | `-` | Get any entity wallet (`User`/`Team`/`Stock`) detail, balance & history |
| `POST` | `/api/v1/transactions/credit` | Auth | `{ "target_wallet_id", "amount" }` | Deposit money into a wallet (`source_wallet_id = nil`) |
| `POST` | `/api/v1/transactions/debit` | Auth | `{ "source_wallet_id", "amount" }` | Withdraw money from a wallet (`target_wallet_id = nil`) |
| `POST` | `/api/v1/transactions/transfer` | Auth | `{ "source_wallet_id", "target_wallet_id", "amount" }` | Transfer funds between two wallets |
| `GET` | `/api/v1/stocks/price` | Auth | `?symbol=TCS` | Demo `LatestStockPrice.price` |
| `GET` | `/api/v1/stocks/prices` | Auth | `?symbols=TCS,INFY` | Demo `LatestStockPrice.prices` |
| `GET` | `/api/v1/stocks/price_all` | Auth | `-` | Demo `LatestStockPrice.price_all` |

---

## Example `curl` Requests

### 1. Login
```bash
curl -X POST http://localhost:3000/api/v1/login \
  -H "Content-Type: application/json" \
  -d '{"email":"alice@example.com","password":"password123"}'
```
Export the returned `session_token`:
```bash
export TOKEN="<paste_session_token_here>"
```

### 2. Check Authenticated User's Wallet
```bash
curl http://localhost:3000/api/v1/wallet \
  -H "Authorization: Bearer $TOKEN"
```

### 3. Inspect Any Entity Wallet (User / Team / Stock)
```bash
curl http://localhost:3000/api/v1/wallets/1 \
  -H "Authorization: Bearer $TOKEN"
```

### 4. Credit (Deposit)
```bash
curl -X POST http://localhost:3000/api/v1/transactions/credit \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"target_wallet_id":1,"amount":1000.00}'
```

### 5. Debit (Withdraw)
```bash
curl -X POST http://localhost:3000/api/v1/transactions/debit \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"source_wallet_id":1,"amount":250.50}'
```

### 6. Transfer Between Wallets
```bash
curl -X POST http://localhost:3000/api/v1/transactions/transfer \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"source_wallet_id":1,"target_wallet_id":3,"amount":500.00}'
```

### 7. LatestStockPrice Endpoints
```bash
# Single stock
curl "http://localhost:3000/api/v1/stocks/price?symbol=TCS" \
  -H "Authorization: Bearer $TOKEN"

# Multiple stocks
curl "http://localhost:3000/api/v1/stocks/prices?symbols=TCS,INFY" \
  -H "Authorization: Bearer $TOKEN"

# All stocks
curl "http://localhost:3000/api/v1/stocks/price_all" \
  -H "Authorization: Bearer $TOKEN"
```

### 8. Logout
```bash
curl -X DELETE http://localhost:3000/api/v1/logout \
  -H "Authorization: Bearer $TOKEN"
```
