# frozen_string_literal: true

require "json"
require "net/http"
require "openssl"
require "uri"

module Autotouch
  DEFAULT_BASE_URL = "https://app.autotouch.ai/api"
  DEFAULT_TIMEOUT = 30

  # Official Ruby HTTP client for the Autotouch AI REST API.
  class Client
    UNSET = Object.new.freeze
    private_constant :UNSET

    HTTP_METHOD_CLASSES = {
      "GET" => Net::HTTP::Get,
      "POST" => Net::HTTP::Post,
      "PUT" => Net::HTTP::Put,
      "PATCH" => Net::HTTP::Patch,
      "DELETE" => Net::HTTP::Delete,
      "HEAD" => Net::HTTP::Head
    }.freeze
    private_constant :HTTP_METHOD_CLASSES

    attr_reader :base_url, :timeout, :user_agent, :auth, :leads, :companies

    def initialize(
      api_key: UNSET,
      base_url: UNSET,
      timeout: DEFAULT_TIMEOUT,
      user_agent: nil,
      http_adapter: nil
    )
      resolved_key = api_key.equal?(UNSET) ? ENV["AUTOTOUCH_API_KEY"] : api_key
      unless resolved_key.is_a?(String) && !resolved_key.strip.empty?
        raise Autotouch::Error,
              "Missing Autotouch API key. Pass api_key: or set the AUTOTOUCH_API_KEY environment variable."
      end

      resolved_base_url = if base_url.equal?(UNSET)
                            env_base_url = ENV["AUTOTOUCH_BASE_URL"]
                            env_base_url && !env_base_url.strip.empty? ? env_base_url : DEFAULT_BASE_URL
                          else
                            base_url
                          end

      unless resolved_base_url.is_a?(String) && !resolved_base_url.strip.empty?
        raise ArgumentError, "base_url must be a non-empty URL."
      end

      cleaned_base_url = resolved_base_url.strip.sub(%r{/+\z}, "")
      validate_base_url!(cleaned_base_url)

      unless timeout.is_a?(Numeric) && timeout > 0
        raise ArgumentError, "timeout must be a positive number of seconds."
      end

      if !http_adapter.nil? && !http_adapter.respond_to?(:call)
        raise ArgumentError, "http_adapter must respond to #call."
      end

      @api_key = resolved_key.strip
      @base_url = cleaned_base_url
      @timeout = timeout
      @user_agent = if !user_agent.nil? && !user_agent.to_s.strip.empty?
                      user_agent.to_s.strip
                    else
                      "autotouch-ruby/#{Autotouch::VERSION}"
                    end
      @http_adapter = http_adapter

      @auth = Resources::Auth.new(self)
      @leads = Resources::Leads.new(self)
      @companies = Resources::Companies.new(self)
    end

    # Redact credentials from inspection output.
    def inspect
      "#<#{self.class.name} base_url=#{@base_url.inspect} timeout=#{@timeout.inspect}>"
    end

    # Send an authenticated HTTP request to the Autotouch API.
    def request(method, path, body: nil, params: nil, headers: nil)
      http_method = method.to_s.upcase
      url = build_url(path, params)

      request_headers = {
        "Authorization" => "Bearer #{@api_key}",
        "Accept" => "application/json",
        "User-Agent" => @user_agent
      }

      has_content_type = false
      if headers.is_a?(Hash)
        headers.each do |name, value|
          key = name.to_s
          has_content_type = true if key.downcase == "content-type"
          request_headers[key] = value.to_s
        end
      end

      encoded_body = nil
      unless body.nil?
        begin
          encoded_body = JSON.generate(body)
        rescue StandardError => e
          raise Autotouch::Error, "Failed to encode request JSON for #{http_method} #{path}: #{e.message}"
        end
        request_headers["Content-Type"] = "application/json" unless has_content_type
      end

      raw_response = dispatch(
        method: http_method,
        url: url,
        headers: request_headers,
        body: encoded_body
      )

      status, response_headers, response_body = normalize_response(raw_response)
      decoded = decode_body(response_body)

      if status >= 400
        message = APIError.extract_message(status, decoded)
        if status == 401
          raise AuthError.new(
            message,
            status_code: status,
            response_body: decoded,
            headers: response_headers
          )
        end

        raise APIError.new(
          message,
          status_code: status,
          response_body: decoded,
          headers: response_headers
        )
      end

      decoded
    end

    private

    def validate_base_url!(url)
      uri = URI.parse(url)
      unless %w[http https].include?(uri.scheme) && uri.host && !uri.host.empty?
        raise ArgumentError, "base_url must be a valid http(s) URL."
      end
    rescue URI::InvalidURIError => e
      raise ArgumentError, "base_url must be a valid http(s) URL: #{e.message}"
    end

    def build_url(path, params)
      normalized_path = path.to_s.start_with?("/") ? path.to_s : "/#{path}"
      url = "#{@base_url}#{normalized_path}"

      if params.is_a?(Hash) && !params.empty?
        pairs = []
        params.each do |key, value|
          next if value.nil?

          if value.is_a?(Array)
            value.each { |item| pairs << [key.to_s, item.to_s] unless item.nil? }
          else
            pairs << [key.to_s, value.to_s]
          end
        end

        unless pairs.empty?
          query_string = URI.encode_www_form(pairs)
          separator = url.include?("?") ? "&" : "?"
          url = "#{url}#{separator}#{query_string}"
        end
      end

      url
    end

    def dispatch(method:, url:, headers:, body:)
      if @http_adapter
        @http_adapter.call(
          method: method,
          url: url,
          headers: headers,
          body: body,
          timeout: @timeout
        )
      else
        perform_net_http(method: method, url: url, headers: headers, body: body)
      end
    rescue Autotouch::Error
      raise
    rescue SocketError, Timeout::Error, Errno::ECONNREFUSED, Errno::ECONNRESET,
           Errno::EHOSTUNREACH, Errno::ETIMEDOUT, IOError, OpenSSL::SSL::SSLError,
           Net::HTTPError, Net::ProtocolError => e
      raise Autotouch::Error, "Network error calling #{method} #{url}: #{e.message}"
    end

    def perform_net_http(method:, url:, headers:, body:)
      uri = URI.parse(url)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = (uri.scheme == "https")
      http.open_timeout = @timeout
      http.read_timeout = @timeout
      http.write_timeout = @timeout if http.respond_to?(:write_timeout=)

      request_class = HTTP_METHOD_CLASSES.fetch(method) do
        raise ArgumentError, "Unsupported HTTP method: #{method}"
      end

      req = request_class.new(uri.request_uri)
      headers.each { |name, value| req[name] = value }
      req.body = body unless body.nil?

      resp = http.request(req)
      resp_headers = {}
      resp.each_header { |name, value| resp_headers[name] = value }

      {
        status: resp.code.to_i,
        headers: resp_headers,
        body: resp.body.to_s
      }
    end

    def normalize_response(raw_response)
      if raw_response.is_a?(Hash)
        status = raw_response[:status] || raw_response["status"] ||
                 raw_response[:status_code] || raw_response["status_code"]
        headers = raw_response[:headers] || raw_response["headers"] || {}
        body = raw_response.key?(:body) ? raw_response[:body] : raw_response["body"]
        return [status.to_i, headers, body]
      end

      if raw_response.respond_to?(:status) || raw_response.respond_to?(:status_code)
        status = raw_response.respond_to?(:status) ? raw_response.status : raw_response.status_code
        headers = raw_response.respond_to?(:headers) ? (raw_response.headers || {}) : {}
        body = raw_response.respond_to?(:body) ? raw_response.body : ""
        return [status.to_i, headers, body]
      end

      raise Autotouch::Error, "Invalid response from http_adapter: expected Hash or response object."
    end

    def decode_body(raw_body)
      return nil if raw_body.nil?
      return raw_body unless raw_body.is_a?(String)
      return nil if raw_body.strip.empty?

      JSON.parse(raw_body)
    rescue JSON::ParserError
      raw_body
    end
  end
end
