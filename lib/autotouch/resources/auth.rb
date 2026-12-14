# frozen_string_literal: true

module Autotouch
  module Resources
    # Authentication inspection endpoints.
    class Auth < Base
      # Verify the API key and inspect granted scopes via GET /auth/check.
      def check
        @client.request(:get, "/auth/check")
      end
    end
  end
end
