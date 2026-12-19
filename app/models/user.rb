require "openssl"
require "securerandom"

class User < ApplicationRecord
  include Walletable

  PBKDF2_ITERATIONS = 100_000
  PBKDF2_KEY_LENGTH = 32
  PBKDF2_DIGEST = "SHA256".freeze

  attr_reader :password

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :name, presence: true
  validates :email, presence: true,
                    uniqueness: { case_sensitive: false },
                    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password_digest, presence: true
  validates :session_token, uniqueness: true, allow_nil: true

  def password=(raw_password)
    @password = raw_password
    return if raw_password.blank?

    salt = SecureRandom.hex(16)
    hash = self.class.pbkdf2_hash(raw_password, salt, PBKDF2_ITERATIONS)
    self.password_digest = "pbkdf2_sha256$#{PBKDF2_ITERATIONS}$#{salt}$#{hash}"
  end

  def authenticate(raw_password)
    return false if raw_password.blank? || password_digest.blank?

    algorithm, iterations_str, salt, expected_hash = password_digest.split("$")
    return false unless algorithm == "pbkdf2_sha256" &&
                        iterations_str.present? &&
                        salt.present? &&
                        expected_hash.present?

    computed_hash = self.class.pbkdf2_hash(raw_password, salt, iterations_str.to_i)
    ActiveSupport::SecurityUtils.secure_compare(computed_hash, expected_hash)
  end

  def generate_session_token!
    token = loop do
      candidate = SecureRandom.hex(32)
      break candidate unless self.class.exists?(session_token: candidate)
    end
    update!(session_token: token)
    token
  end

  def invalidate_session_token!
    update!(session_token: nil)
  end

  def self.authenticate_by_token(token)
    return nil if token.blank?

    user = find_by(session_token: token)
    return nil unless user&.session_token.present?
    return nil unless ActiveSupport::SecurityUtils.secure_compare(user.session_token, token)

    user
  end

  def self.pbkdf2_hash(password, salt, iterations)
    OpenSSL::PKCS5.pbkdf2_hmac(
      password.to_s,
      salt,
      iterations,
      PBKDF2_KEY_LENGTH,
      PBKDF2_DIGEST
    ).unpack1("H*")
  end
end
