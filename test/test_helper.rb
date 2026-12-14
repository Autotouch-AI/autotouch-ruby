# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "json"
require "minitest/autorun"
require "autotouch"

class MockAdapter
  attr_reader :requests

  def initialize(responses = [], &handler)
    @responses = responses.dup
    @handler = handler
    @requests = []
  end

  def call(method:, url:, headers:, body:, timeout:)
    parsed_body = body && !body.empty? ? JSON.parse(body) : nil
    record = {
      method: method,
      url: url,
      headers: headers,
      body: body,
      parsed_body: parsed_body,
      timeout: timeout
    }
    @requests << record

    return @handler.call(record) if @handler

    raise "Unexpected HTTP request: #{method} #{url}" if @responses.empty?

    next_response = @responses.shift
    raise next_response if next_response.is_a?(Exception)

    next_response
  end

  def last_request
    @requests.last
  end
end

def json_response(payload, status: 200, headers: {})
  {
    status: status,
    headers: { "content-type" => "application/json" }.merge(headers),
    body: payload.is_a?(String) ? payload : JSON.generate(payload)
  }
end
