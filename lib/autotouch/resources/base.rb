# frozen_string_literal: true

require "uri"

module Autotouch
  module Resources
    # Shared helpers for API resource classes.
    class Base
      def initialize(client)
        @client = client
      end

      private

      def merge_options(attributes, kwargs)
        if !attributes.nil? && !attributes.is_a?(Hash)
          raise ArgumentError, "Expected a Hash of attributes, got #{attributes.class}."
        end

        merged = {}
        (attributes || {}).each do |key, value|
          merged[key.to_s] = value unless value.nil?
        end
        kwargs.each do |key, value|
          if value.nil?
            merged.delete(key.to_s)
          else
            merged[key.to_s] = value
          end
        end
        merged
      end

      def normalize_id(value, label)
        unless value.is_a?(String)
          raise ArgumentError, "#{label} must be a non-empty string."
        end

        cleaned = value.strip
        raise ArgumentError, "#{label} must be a non-empty string." if cleaned.empty?

        cleaned
      end

      def normalize_ids(values, label)
        raw = values.is_a?(Array) ? values : [values]
        ids = raw.filter_map do |item|
          next unless item.is_a?(String) || item.is_a?(Integer)

          cleaned = item.to_s.strip
          cleaned unless cleaned.empty?
        end

        if ids.empty?
          raise ArgumentError, "#{label} must contain at least one non-empty ID."
        end

        ids
      end

      def encode_segment(value)
        URI.encode_www_form_component(value).gsub("+", "%20")
      end
    end
  end
end
