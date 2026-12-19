module Api
  module V1
    class SessionsController < BaseController
      skip_before_action :authenticate_user!, only: [ :create ]

      # POST /api/v1/login
      def create
        email = params[:email].to_s.strip.downcase
        password = params[:password].to_s

        user = User.find_by(email: email)

        if user&.authenticate(password)
          token = user.generate_session_token!
          render_ok({
            session_token: token,
            user: {
              id: user.id,
              name: user.name,
              email: user.email,
              wallet_id: user.wallet.id
            }
          })
        else
          render_error(
            code: "invalid_credentials",
            message: "Invalid email or password",
            status: :unauthorized
          )
        end
      end

      # DELETE /api/v1/logout
      def destroy
        current_user.invalidate_session_token!
        render_ok({ message: "Logged out successfully" })
      end
    end
  end
end
