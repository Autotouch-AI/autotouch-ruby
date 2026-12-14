# frozen_string_literal: true

require_relative "test_helper"

class TestAuth < Minitest::Test
  def test_check_returns_identity_and_scopes
    payload = {
      "ok" => true,
      "auth_type" => "api_key",
      "user_id" => "usr_1",
      "email" => "rep@acme.com",
      "organization_id" => "org_1",
      "granted_scopes" => %w[leads:read leads:write companies:read companies:write]
    }
    adapter = MockAdapter.new([json_response(payload)])
    client = Autotouch::Client.new(api_key: "at_live_123", http_adapter: adapter)

    result = client.auth.check
    assert_equal payload, result
    assert_equal "GET", adapter.last_request[:method]
    assert_equal "https://app.autotouch.ai/api/auth/check", adapter.last_request[:url]
    assert_equal "Bearer at_live_123", adapter.last_request[:headers]["Authorization"]
  end

  def test_check_raises_auth_error_on_401
    adapter = MockAdapter.new([json_response({ "detail" => "Unauthorized" }, status: 401)])
    client = Autotouch::Client.new(api_key: "revoked", http_adapter: adapter)

    assert_raises(Autotouch::AuthError) { client.auth.check }
  end
end
