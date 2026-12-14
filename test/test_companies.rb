# frozen_string_literal: true

require_relative "test_helper"

class TestCompanies < Minitest::Test
  def test_create_company_coerces_employee_count_to_string
    adapter = MockAdapter.new([json_response({ "id" => "co_1", "name" => "Acme Corp" })])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    company = client.companies.create(
      name: "Acme Corp",
      domain: "acme.com",
      employee_count: 120,
      city: nil
    )

    assert_equal "co_1", company["id"]
    assert_equal "POST", adapter.last_request[:method]
    assert_equal "https://app.autotouch.ai/api/companies/", adapter.last_request[:url]
    assert_equal(
      { "name" => "Acme Corp", "domain" => "acme.com", "employee_count" => "120" },
      adapter.last_request[:parsed_body]
    )
  end

  def test_get_company_with_optional_query_params
    adapter = MockAdapter.new([json_response({ "id" => "co_1" })])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    company = client.companies.get("co_1", include_custom_fields: true)
    assert_equal "co_1", company["id"]
    assert_equal "GET", adapter.last_request[:method]
    assert_equal "https://app.autotouch.ai/api/companies/co_1?include_custom_fields=true", adapter.last_request[:url]

    assert_raises(ArgumentError) { client.companies.get("") }
  end

  def test_update_company_patches_and_rejects_domain
    adapter = MockAdapter.new([json_response({ "id" => "co_1", "industry" => "B2B SaaS" })])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    updated = client.companies.update("co_1", industry: "B2B SaaS", employee_count: 250)
    assert_equal "B2B SaaS", updated["industry"]
    assert_equal "PATCH", adapter.last_request[:method]
    assert_equal "https://app.autotouch.ai/api/companies/co_1", adapter.last_request[:url]
    assert_equal(
      { "industry" => "B2B SaaS", "employee_count" => "250" },
      adapter.last_request[:parsed_body]
    )

    err_sym = assert_raises(ArgumentError) { client.companies.update("co_1", domain: "new.com") }
    assert_includes err_sym.message, "domain"

    err_str = assert_raises(ArgumentError) { client.companies.update("co_1", { "domain" => "new.com" }) }
    assert_includes err_str.message, "domain"
  end

  def test_query_companies_sets_defaults_and_validates_limit
    adapter = MockAdapter.new([
      json_response({ "companies" => [{ "id" => "co_1" }], "has_more" => false }),
      json_response({ "companies" => [], "has_more" => false })
    ])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    page = client.companies.query(search: "acme.com")
    assert_equal "co_1", page.dig("companies", 0, "id")
    assert_equal "POST", adapter.requests[0][:method]
    assert_equal "https://app.autotouch.ai/api/companies/query", adapter.requests[0][:url]
    assert_equal(
      { "search" => "acme.com", "qualified_only" => false, "limit" => 25 },
      adapter.requests[0][:parsed_body]
    )

    client.companies.query(qualified_only: true, limit: 50)
    assert_equal(
      { "qualified_only" => true, "limit" => 50 },
      adapter.requests[1][:parsed_body]
    )

    assert_raises(ArgumentError) { client.companies.query(limit: 0) }
    assert_raises(ArgumentError) { client.companies.query(limit: "25") }
  end

  def test_delete_companies_canonical_payload
    adapter = MockAdapter.new([
      json_response({ "deleted" => 1 }),
      json_response({ "deleted" => 2 })
    ])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    client.companies.delete("co_1")
    assert_equal "POST", adapter.requests[0][:method]
    assert_equal "https://app.autotouch.ai/api/companies/delete", adapter.requests[0][:url]
    assert_equal(
      { "selection" => { "mode" => "ids", "ids" => ["co_1"] } },
      adapter.requests[0][:parsed_body]
    )

    client.companies.delete(%w[co_1 co_2])
    assert_equal(
      { "selection" => { "mode" => "ids", "ids" => %w[co_1 co_2] } },
      adapter.requests[1][:parsed_body]
    )

    assert_raises(ArgumentError) { client.companies.delete([]) }
  end
end
