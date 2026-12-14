# frozen_string_literal: true

module Autotouch
  # Base exception for all errors raised by the Autotouch Ruby SDK.
  class Error < StandardError; end

  # Raised when the Autotouch API returns an HTTP 4xx or 5xx error response.
  class APIError < Error
    attr_reader :status_code, :response_body, :headers, :raw_message

    def initialize(message, status_code:, response_body: nil, headers: {})
      @raw_message = message.to_s
      @status_code = status_code.to_i
      @response_body = response_body
      @headers = normalize_headers(headers)
      super("HTTP #{@status_code}: #{@raw_message}")
    end

    # Look up a response header case-insensitively.
    def header(name)
      @headers[name.to_s.downcase]
    end

    # Extract a human-readable message from an Autotouch API error body.
    def self.extract_message(status_code, response_body)
      if response_body.is_a?(Hash)
        detail = fetch_key(response_body, "detail")

        if detail.is_a?(Array)
          messages = detail.filter_map do |item|
            next unless item.is_a?(Hash)

            msg = fetch_key(item, "msg")
            msg.to_s.strip unless msg.nil? || msg.to_s.strip.empty?
          end
          return messages.join("; ") unless messages.empty?
        elsif detail.is_a?(Hash)
          %w[message error detail].each do |key|
            value = fetch_key(detail, key)
            return value.strip if value.is_a?(String) && !value.strip.empty?
          end
        elsif detail.is_a?(String) && !detail.strip.empty?
          return detail.strip
        end

        %w[message error].each do |key|
          value = fetch_key(response_body, key)
          return value.strip if value.is_a?(String) && !value.strip.empty?
        end
      elsif response_body.is_a?(String) && !response_body.strip.empty?
        return response_body.strip
      end

      "Request failed with status #{status_code}"
    end

    def self.fetch_key(hash, key)
      return hash[key] if hash.key?(key)

      sym = key.to_sym
      hash.key?(sym) ? hash[sym] : nil
    end
    private_class_method :fetch_key

    private

    def normalize_headers(raw_headers)
      return {} unless raw_headers.is_a?(Hash)

      raw_headers.each_with_object({}) do |(key, value), acc|
        acc[key.to_s.downcase] = value.is_a?(Array) ? value.join(", ") : value.to_s
      end
    end
  end

  # Raised when authentication with the Autotouch API fails (HTTP 401).
  class AuthError < APIError; end
end
