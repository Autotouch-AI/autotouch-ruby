# frozen_string_literal: true

require_relative "test_helper"

class TestClient < Minitest::Test
  ResponseStruct = Struct.new(:status, :headers, :body, keyword_init: true)

  def setup
    @orig_api_key = ENV["AUTOTOUCH_API_KEY"]
    @orig_base_url = ENV["AUTOTOUCH_BASE_URL"]
    ENV.delete("AUTOTOUCH_API_KEY")
    ENV.delete("AUTOTOUCH_BASE_URL")
  end

  def teardown
    if @orig_api_key.nil?
      ENV.delete("AUTOTOUCH_API_KEY")
    else
      ENV["AUTOTOUCH_API_KEY"] = @orig_api_key
    end

    if @orig_base_url.nil?
      ENV.delete("AUTOTOUCH_BASE_URL")
    else
      ENV["AUTOTOUCH_BASE_URL"] = @orig_base_url
    end
  end

  def test_raises_when_api_key_missing
    err = assert_raises(Autotouch::Error) { Autotouch::Client.new }
    assert_includes err.message, "AUTOTOUCH_API_KEY"
  end

  def test_raises_when_api_key_blank
    assert_raises(Autotouch::Error) { Autotouch::Client.new(api_key: "   ") }
  end

  def test_reads_api_key_and_base_url_from_env
    ENV["AUTOTOUCH_API_KEY"] = "env-key-123"
    ENV["AUTOTOUCH_BASE_URL"] = "https://custom.autotouch.ai/api/"

    adapter = MockAdapter.new([json_response({ "ok" => true })])
    client = Autotouch::Client.new(http_adapter: adapter)

    assert_equal "https://custom.autotouch.ai/api", client.base_url
    client.auth.check
    assert_equal "Bearer env-key-123", adapter.last_request[:headers]["Authorization"]
    assert_equal "https://custom.autotouch.ai/api/auth/check", adapter.last_request[:url]
  end

  def test_default_base_url_timeout_and_user_agent
    client = Autotouch::Client.new(api_key: "key-1")
    assert_equal "https://app.autotouch.ai/api", client.base_url
    assert_equal 30, client.timeout
    assert_equal "autotouch-ruby/#{Autotouch::VERSION}", client.user_agent
  end

  def test_inspect_redacts_api_key
    client = Autotouch::Client.new(api_key: "super-secret-token")
    refute_includes client.inspect, "super-secret-token"
    assert_includes client.inspect, "https://app.autotouch.ai/api"
  end

  def test_invalid_base_url_and_timeout_and_adapter
    assert_raises(ArgumentError) { Autotouch::Client.new(api_key: "k", base_url: "") }
    assert_raises(ArgumentError) { Autotouch::Client.new(api_key: "k", base_url: "ftp://example.com") }
    assert_raises(ArgumentError) { Autotouch::Client.new(api_key: "k", timeout: 0) }
    assert_raises(ArgumentError) { Autotouch::Client.new(api_key: "k", timeout: -5) }
    assert_raises(ArgumentError) { Autotouch::Client.new(api_key: "k", timeout: "30") }
    assert_raises(ArgumentError) { Autotouch::Client.new(api_key: "k", http_adapter: "not-callable") }
  end

  def test_headers_and_content_type_behavior
    adapter = MockAdapter.new([
      json_response({ "ok" => true }),
      json_response({ "id" => "lead_1" })
    ])
    client = Autotouch::Client.new(api_key: "tok_123", timeout: 15, http_adapter: adapter)

    client.request(:get, "/auth/check")
    get_req = adapter.requests[0]
    assert_equal "GET", get_req[:method]
    assert_equal "Bearer tok_123", get_req[:headers]["Authorization"]
    assert_equal "application/json", get_req[:headers]["Accept"]
    assert_equal "autotouch-ruby/#{Autotouch::VERSION}", get_req[:headers]["User-Agent"]
    refute get_req[:headers].key?("Content-Type")
    assert_nil get_req[:body]
    assert_equal 15, get_req[:timeout]

    client.request(:post, "/leads/", body: { email: "a@example.com" })
    post_req = adapter.requests[1]
    assert_equal "application/json", post_req[:headers]["Content-Type"]
    assert_equal({ "email" => "a@example.com" }, post_req[:parsed_body])
  end

  def test_supports_struct_response_from_adapter
    adapter = ->(**_kwargs) { ResponseStruct.new(status: 200, headers: {}, body: '{"ok":true}') }
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)
    assert_equal({ "ok" => true }, client.auth.check)
  end

  def test_empty_204_response_returns_nil
    adapter = MockAdapter.new([{ status: 204, headers: {}, body: "" }])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)
    assert_nil client.request(:delete, "/leads/1")
  end

  def test_401_raises_auth_error
    adapter = MockAdapter.new([
      json_response(
        { "detail" => "Invalid or expired API key" },
        status: 401,
        headers: { "X-Request-Id" => "req_abc" }
      )
    ])
    client = Autotouch::Client.new(api_key: "bad-key", http_adapter: adapter)

    err = assert_raises(Autotouch::AuthError) { client.auth.check }
    assert_kind_of Autotouch::APIError, err
    assert_kind_of Autotouch::Error, err
    assert_equal 401, err.status_code
    assert_equal "Invalid or expired API key", err.raw_message
    assert_equal "HTTP 401: Invalid or expired API key", err.message
    assert_equal "req_abc", err.header("x-request-id")
    assert_equal({ "detail" => "Invalid or expired API key" }, err.response_body)
  end

  def test_422_extracts_fastapi_validation_messages
    body = {
      "detail" => [
        { "loc" => %w[body email], "msg" => "value is not a valid email address" },
        { "loc" => %w[body limit], "msg" => "ensure this value is greater than 0" }
      ]
    }
    adapter = MockAdapter.new([json_response(body, status: 422)])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    err = assert_raises(Autotouch::APIError) { client.leads.create(email: "nope") }
    refute_kind_of Autotouch::AuthError, err
    assert_equal 422, err.status_code
    assert_equal "value is not a valid email address; ensure this value is greater than 0", err.raw_message
  end

  def test_error_message_extraction_fallbacks
    assert_equal "Nested msg", Autotouch::APIError.extract_message(400, { "detail" => { "message" => "Nested msg" } })
    assert_equal "Top error", Autotouch::APIError.extract_message(500, { "error" => "Top error" })
    assert_equal "Plain text failure", Autotouch::APIError.extract_message(502, "Plain text failure")
    assert_equal "Request failed with status 503", Autotouch::APIError.extract_message(503, nil)
  end

  def test_network_error_wrapped_in_autotouch_error
    adapter = MockAdapter.new([SocketError.new("Failed to open TCP connection")])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    err = assert_raises(Autotouch::Error) { client.auth.check }
    refute_kind_of Autotouch::APIError, err
    assert_includes err.message, "Network error calling GET"
  end

  def test_query_params_encoding
    adapter = MockAdapter.new([json_response({ "id" => "co_1" })])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    client.request(:get, "/companies/co_1", params: { include_custom_fields: true, tag: %w[a b], empty: nil })
    assert_equal(
      "https://app.autotouch.ai/api/companies/co_1?include_custom_fields=true&tag=a&tag=b",
      adapter.last_request[:url]
    )
  end
end
