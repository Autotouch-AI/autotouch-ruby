# frozen_string_literal: true

module Autotouch
  module Resources
    # Endpoints for creating, retrieving, updating, querying, and deleting companies.
    class Companies < Base
      # Create a new company via POST /companies/.
      #
      # Numeric `employee_count` values are serialized as strings per the Autotouch API contract.
      def create(attributes = nil, **kwargs)
        body = merge_options(attributes, kwargs)
        coerce_employee_count!(body)
        @client.request(:post, "/companies/", body: body)
      end

      # Fetch a single company by ID via GET /companies/{id}.
      def get(company_id, params = nil, **kwargs)
        normalized_id = normalize_id(company_id, "company_id")
        query_params = merge_options(params, kwargs)
        @client.request(
          :get,
          "/companies/#{encode_segment(normalized_id)}",
          params: query_params.empty? ? nil : query_params
        )
      end

      # Update an existing company via PATCH /companies/{id}.
      #
      # Note: `domain` cannot be updated via PATCH /companies/{id}.
      def update(company_id, attributes = nil, **kwargs)
        normalized_id = normalize_id(company_id, "company_id")
        body = merge_options(attributes, kwargs)

        if body.key?("domain")
          raise ArgumentError, 'Field "domain" cannot be updated via PATCH /companies/{id}.'
        end

        coerce_employee_count!(body)
        @client.request(:patch, "/companies/#{encode_segment(normalized_id)}", body: body)
      end

      # Search, filter, and paginate companies via POST /companies/query.
      def query(params = nil, **kwargs)
        body = merge_options(params, kwargs)

        body["qualified_only"] = body.key?("qualified_only") ? !!body["qualified_only"] : false
        body["limit"] = 25 unless body.key?("limit")

        limit = body["limit"]
        unless limit.is_a?(Integer) && limit >= 1
          raise ArgumentError, "limit must be an integer greater than or equal to 1."
        end

        @client.request(:post, "/companies/query", body: body)
      end

      # Delete one or more companies from the workspace via POST /companies/delete.
      def delete(company_ids)
        ids = normalize_ids(company_ids, "company_ids")
        @client.request(
          :post,
          "/companies/delete",
          body: {
            "selection" => {
              "mode" => "ids",
              "ids" => ids
            }
          }
        )
      end

      private

      def coerce_employee_count!(body)
        return unless body.key?("employee_count")

        value = body["employee_count"]
        body["employee_count"] = value.to_s if value.is_a?(Integer) || value.is_a?(Float)
      end
    end
  end
end
