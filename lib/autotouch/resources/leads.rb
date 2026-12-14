# frozen_string_literal: true

module Autotouch
  module Resources
    # Endpoints for creating, retrieving, updating, querying, upserting, and deleting leads.
    class Leads < Base
      CONTACT_CHANNEL_FIELDS = %w[
        email
        emails
        email_addresses
        emailAddresses
        phone
        phones
        phone_number
        primary_phone
        phone_numbers
        phoneNumbers
      ].freeze

      # Create a new lead via POST /leads/.
      def create(attributes = nil, **kwargs)
        body = merge_options(attributes, kwargs)
        @client.request(:post, "/leads/", body: body)
      end

      # Fetch a single lead by ID via GET /leads/{id}.
      def get(lead_id)
        normalized_id = normalize_id(lead_id, "lead_id")
        @client.request(:get, "/leads/#{encode_segment(normalized_id)}")
      end

      # Update scalar profile fields on an existing lead via PUT /leads/{id}.
      #
      # Contact channels (emails and phones) cannot be modified through PUT /leads/{id};
      # use {#add_contact_channels} (POST /leads/{id}/contact-channels) instead.
      def update(lead_id, attributes = nil, **kwargs)
        normalized_id = normalize_id(lead_id, "lead_id")
        body = merge_options(attributes, kwargs)

        CONTACT_CHANNEL_FIELDS.each do |field|
          next unless body.key?(field)

          raise ArgumentError,
                "Field #{field.inspect} cannot be updated via PUT /leads/{id}. " \
                "Use add_contact_channels() to add or merge contact channels."
        end

        @client.request(:put, "/leads/#{encode_segment(normalized_id)}", body: body)
      end

      # Add or merge email and phone contact channels onto a lead via
      # POST /leads/{id}/contact-channels.
      #
      # Accepted keys: emails (or email_addresses), phones (or phone_numbers).
      def add_contact_channels(lead_id, channels = nil, **kwargs)
        normalized_id = normalize_id(lead_id, "lead_id")
        body = merge_options(channels, kwargs)

        has_emails = body.key?("emails") || body.key?("email_addresses") || body.key?("emailAddresses")
        has_phones = body.key?("phones") || body.key?("phone_numbers") || body.key?("phoneNumbers")

        unless has_emails || has_phones
          raise ArgumentError, "Provide at least one of emails, email_addresses, phones, or phone_numbers."
        end

        if body.key?("emails") && (body.key?("email_addresses") || body.key?("emailAddresses"))
          raise ArgumentError, "Provide emails or email_addresses, not both."
        end

        if body.key?("phones") && (body.key?("phone_numbers") || body.key?("phoneNumbers"))
          raise ArgumentError, "Provide phones or phone_numbers, not both."
        end

        @client.request(:post, "/leads/#{encode_segment(normalized_id)}/contact-channels", body: body)
      end

      # Search, filter, and paginate leads via POST /leads/query.
      #
      # Emails on returned leads appear in `email_addresses[].address`.
      def query(params = nil, **kwargs)
        body = merge_options(params, kwargs)

        pagination = {}
        if body["pagination"].is_a?(Hash)
          body.delete("pagination").each do |key, value|
            pagination[key.to_s] = value unless value.nil?
          end
        elsif body.key?("pagination")
          raise ArgumentError, "pagination must be a Hash."
        end

        pagination["limit"] = body.delete("limit") if body.key?("limit")
        pagination["cursor"] = body.delete("cursor") if body.key?("cursor")
        pagination["limit"] = 25 unless pagination.key?("limit")

        limit = pagination["limit"]
        unless limit.is_a?(Integer) && limit >= 1
          raise ArgumentError, "limit must be an integer greater than or equal to 1."
        end

        body["pagination"] = pagination
        @client.request(:post, "/leads/query", body: body)
      end

      # Find a lead by exact email match (case-insensitive across `email` and
      # `email_addresses[].address`) and update its scalar profile fields, or
      # create a new lead when no match exists.
      def upsert_by_email(email, attributes = nil, **kwargs)
        normalized_email = normalize_id(email, "email")
        target_lower = normalized_email.downcase
        attrs = merge_options(attributes, kwargs)

        page = query(search: normalized_email, limit: 25)
        leads = page.is_a?(Hash) && page["leads"].is_a?(Array) ? page["leads"] : []

        existing_lead = nil
        existing_id = nil

        leads.each do |lead|
          next unless lead.is_a?(Hash)
          next unless lead_matches_email?(lead, target_lower)

          raw_id = lead["id"] || lead["_id"]
          next if raw_id.nil? || raw_id.to_s.strip.empty?

          existing_lead = lead
          existing_id = raw_id.to_s.strip
          break
        end

        if existing_id
          scalar_updates = attrs.reject do |key, _|
            CONTACT_CHANNEL_FIELDS.include?(key) || key == "custom_fields"
          end

          return update(existing_id, scalar_updates) unless scalar_updates.empty?

          return existing_lead
        end

        create(attrs.merge("email" => normalized_email))
      end

      # Delete one or more leads by ID via POST /leads/delete.
      def delete(lead_ids)
        ids = normalize_ids(lead_ids, "lead_ids")
        @client.request(
          :post,
          "/leads/delete",
          body: {
            "selection" => {
              "mode" => "ids",
              "ids" => ids
            }
          }
        )
      end

      private

      def lead_matches_email?(lead, target_lower)
        primary = lead["email"]
        return true if primary.is_a?(String) && primary.strip.downcase == target_lower

        email_addresses = lead["email_addresses"]
        return false unless email_addresses.is_a?(Array)

        email_addresses.any? do |entry|
          if entry.is_a?(String)
            entry.strip.downcase == target_lower
          elsif entry.is_a?(Hash)
            %w[address email value].any? do |key|
              val = entry[key]
              val.is_a?(String) && val.strip.downcase == target_lower
            end
          else
            false
          end
        end
      end
    end
  end
end
