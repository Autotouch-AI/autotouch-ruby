# frozen_string_literal: true

require_relative "test_helper"

class TestLeads < Minitest::Test
  def test_create_lead_strips_nil_and_posts_json
    adapter = MockAdapter.new([json_response({ "id" => "lead_1", "email" => "alex@acme.com" })])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    lead = client.leads.create(
      email: "alex@acme.com",
      first_name: "Alex",
      last_name: nil,
      title: "VP of Sales"
    )

    assert_equal "lead_1", lead["id"]
    assert_equal "POST", adapter.last_request[:method]
    assert_equal "https://app.autotouch.ai/api/leads/", adapter.last_request[:url]
    assert_equal(
      { "email" => "alex@acme.com", "first_name" => "Alex", "title" => "VP of Sales" },
      adapter.last_request[:parsed_body]
    )
  end

  def test_get_lead_encodes_id_and_validates_non_empty
    adapter = MockAdapter.new([json_response({ "id" => "lead/1 2" })])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    lead = client.leads.get("lead/1 2")
    assert_equal "lead/1 2", lead["id"]
    assert_equal "GET", adapter.last_request[:method]
    assert_equal "https://app.autotouch.ai/api/leads/lead%2F1%202", adapter.last_request[:url]

    assert_raises(ArgumentError) { client.leads.get("   ") }
    assert_raises(ArgumentError) { client.leads.get(nil) }
  end

  def test_update_lead_allows_scalar_fields_and_rejects_contact_channels
    adapter = MockAdapter.new([json_response({ "id" => "lead_1", "title" => "SVP of Sales" })])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    updated = client.leads.update("lead_1", title: "SVP of Sales", lead_status: "qualified")
    assert_equal "SVP of Sales", updated["title"]
    assert_equal "PUT", adapter.last_request[:method]
    assert_equal "https://app.autotouch.ai/api/leads/lead_1", adapter.last_request[:url]
    assert_equal({ "title" => "SVP of Sales", "lead_status" => "qualified" }, adapter.last_request[:parsed_body])

    %i[email emails email_addresses phone phones phone_number primary_phone phone_numbers].each do |field|
      err = assert_raises(ArgumentError) { client.leads.update("lead_1", field => "val") }
      assert_includes err.message, "add_contact_channels"
    end
  end

  def test_add_contact_channels_posts_to_endpoint_and_validates_inputs
    adapter = MockAdapter.new([json_response({ "id" => "lead_1", "added" => 2 })])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    result = client.leads.add_contact_channels(
      "lead_1",
      emails: ["alex.rivera@acme.com"],
      phones: ["+1-555-0100"]
    )

    assert_equal 2, result["added"]
    assert_equal "POST", adapter.last_request[:method]
    assert_equal "https://app.autotouch.ai/api/leads/lead_1/contact-channels", adapter.last_request[:url]
    assert_equal(
      { "emails" => ["alex.rivera@acme.com"], "phones" => ["+1-555-0100"] },
      adapter.last_request[:parsed_body]
    )

    assert_raises(ArgumentError) { client.leads.add_contact_channels("lead_1") }
    assert_raises(ArgumentError) do
      client.leads.add_contact_channels("lead_1", emails: ["a@b.com"], email_addresses: ["a@b.com"])
    end
    assert_raises(ArgumentError) do
      client.leads.add_contact_channels("lead_1", phones: ["+15550100"], phone_numbers: ["+15550100"])
    end
  end

  def test_query_leads_builds_pagination_and_returns_email_addresses
    response = {
      "leads" => [
        {
          "id" => "lead_1",
          "email_addresses" => [{ "address" => "alex@acme.com", "primary" => true }]
        }
      ],
      "has_more" => false,
      "total_count" => 1
    }
    adapter = MockAdapter.new([json_response(response)])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    page = client.leads.query(search: "acme.com", limit: 10, cursor: "cur_1", include_count: true)
    assert_equal "alex@acme.com", page.dig("leads", 0, "email_addresses", 0, "address")
    assert_equal "POST", adapter.last_request[:method]
    assert_equal "https://app.autotouch.ai/api/leads/query", adapter.last_request[:url]
    assert_equal(
      {
        "search" => "acme.com",
        "include_count" => true,
        "pagination" => { "limit" => 10, "cursor" => "cur_1" }
      },
      adapter.last_request[:parsed_body]
    )

    assert_raises(ArgumentError) { client.leads.query(limit: 0) }
    assert_raises(ArgumentError) { client.leads.query(limit: "10") }
    assert_raises(ArgumentError) { client.leads.query(pagination: "bad") }
  end

  def test_upsert_by_email_updates_existing_match_from_email_addresses
    adapter = MockAdapter.new([
      json_response({
        "leads" => [
          {
            "id" => "lead_other",
            "email_addresses" => [{ "address" => "alex+other@acme.com" }]
          },
          {
            "id" => "lead_42",
            "email_addresses" => [{ "address" => "ALEX@ACME.COM" }]
          }
        ]
      }),
      json_response({ "id" => "lead_42", "title" => "CRO" })
    ])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    result = client.leads.upsert_by_email(
      "alex@acme.com",
      title: "CRO",
      phone_number: "+1-555-0100",
      custom_fields: { "tier" => "A" }
    )

    assert_equal "lead_42", result["id"]
    assert_equal 2, adapter.requests.length
    assert_equal "POST", adapter.requests[0][:method]
    assert_equal "https://app.autotouch.ai/api/leads/query", adapter.requests[0][:url]
    assert_equal "PUT", adapter.requests[1][:method]
    assert_equal "https://app.autotouch.ai/api/leads/lead_42", adapter.requests[1][:url]
    assert_equal({ "title" => "CRO" }, adapter.requests[1][:parsed_body])
  end

  def test_upsert_by_email_returns_existing_when_no_scalar_updates
    existing = { "_id" => "lead_77", "email" => "alex@acme.com", "title" => "VP" }
    adapter = MockAdapter.new([json_response({ "leads" => [existing] })])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    result = client.leads.upsert_by_email("alex@acme.com")
    assert_equal existing, result
    assert_equal 1, adapter.requests.length
  end

  def test_upsert_by_email_creates_when_no_exact_match
    adapter = MockAdapter.new([
      json_response({
        "leads" => [
          { "id" => "lead_99", "email_addresses" => [{ "address" => "other@acme.com" }] }
        ]
      }),
      json_response({ "id" => "lead_new", "email" => "alex@acme.com" })
    ])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    result = client.leads.upsert_by_email("alex@acme.com", first_name: "Alex", phone_number: "+1-555-0100")
    assert_equal "lead_new", result["id"]
    assert_equal "POST", adapter.requests[1][:method]
    assert_equal "https://app.autotouch.ai/api/leads/", adapter.requests[1][:url]
    assert_equal(
      { "first_name" => "Alex", "phone_number" => "+1-555-0100", "email" => "alex@acme.com" },
      adapter.requests[1][:parsed_body]
    )
  end

  def test_delete_single_and_batch_canonical_payload
    adapter = MockAdapter.new([
      json_response({ "deleted" => 1 }),
      json_response({ "deleted" => 2 })
    ])
    client = Autotouch::Client.new(api_key: "k", http_adapter: adapter)

    client.leads.delete("lead_1")
    assert_equal "POST", adapter.requests[0][:method]
    assert_equal "https://app.autotouch.ai/api/leads/delete", adapter.requests[0][:url]
    assert_equal(
      { "selection" => { "mode" => "ids", "ids" => ["lead_1"] } },
      adapter.requests[0][:parsed_body]
    )

    client.leads.delete(["lead_1", " lead_2 "])
    assert_equal(
      { "selection" => { "mode" => "ids", "ids" => %w[lead_1 lead_2] } },
      adapter.requests[1][:parsed_body]
    )

    assert_raises(ArgumentError) { client.leads.delete([]) }
    assert_raises(ArgumentError) { client.leads.delete("   ") }
  end
end
