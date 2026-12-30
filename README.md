# Autotouch Ruby SDK (`autotouch`)

Official Ruby SDK for [Autotouch AI](https://www.autotouch.ai) — the outbound harness for AI sales engagement.

Autotouch is the outbound harness that puts account research, buying signals, verified emails and mobile numbers, multichannel sequences, a parallel dialer (up to 6 lines at once), and a unified inbox in one workspace—so both AI agents and reps work from the full context, whether you automate outreach or keep rep approval in the loop.

Built for teams that integrate outbound with their own systems, the `autotouch` gem wraps the [Autotouch REST API](https://www.autotouch.ai/docs/api/quickstart) with zero external runtime dependencies—pure Ruby stdlib (`net/http`, `json`, and `uri`).

## Features

- **Zero runtime dependencies** — uses Ruby's built-in `net/http`, `json`, and `uri` libraries.
- **Ruby 3.1+ support** — verified across Ruby 3.1, 3.2, 3.3, and 3.4.
- **Typed exceptions** — `Autotouch::AuthError` (HTTP 401), `Autotouch::APIError` (HTTP 4xx/5xx), and `Autotouch::Error`.
- **Full Leads, Companies, and Auth coverage** — including `upsert_by_email`, `add_contact_channels`, pagination, and batch deletes.
- **Injectable HTTP adapter** — swap in custom transport logic or test doubles via `http_adapter:`.

## Requirements

- Ruby 3.1 or higher

## Installation

Install the gem directly:

```bash
gem install autotouch
```

Or add it to your `Gemfile`:

```ruby
gem "autotouch", "~> 0.1"
```

Then run:

```bash
bundle install
```

## Authentication

Create a scoped Developer API Key in the [Autotouch app](https://app.autotouch.ai) under **Settings -> Developer API Keys**. See the [REST API Quickstart](https://www.autotouch.ai/docs/api/quickstart) for required scopes (`leads:read`, `leads:write`, `companies:read`, `companies:write`).

Export `AUTOTOUCH_API_KEY` in your environment:

```bash
export AUTOTOUCH_API_KEY="your-api-key"
```

Or pass `api_key:` directly to `Autotouch::Client.new`:

```ruby
require "autotouch"

# Reads ENV["AUTOTOUCH_API_KEY"] automatically
client = Autotouch::Client.new

auth = client.auth.check
puts auth["email"]
```

You can also customize `base_url:`, `timeout:`, or `http_adapter:`:

```ruby
client = Autotouch::Client.new(
  api_key: ENV["AUTOTOUCH_API_KEY"],
  base_url: "https://app.autotouch.ai/api",
  timeout: 30
)
```

## Quickstart

### Leads

```ruby
require "autotouch"

client = Autotouch::Client.new

# Create a lead
lead = client.leads.create(
  email: "alex@acme.com",
  first_name: "Alex",
  last_name: "Rivera",
  title: "VP of Sales",
  company_name: "Acme Corp",
  company_domain: "acme.com",
  lead_status: "qualified"
)
lead_id = lead["id"]

# Fetch a lead by ID
fetched = client.leads.get(lead_id)

# Query leads (emails are returned in email_addresses[].address)
page = client.leads.query(search: "acme.com", limit: 25)
page.fetch("leads", []).each do |item|
  primary_email = item.dig("email_addresses", 0, "address") || item["email"]
  puts "#{item['id']} #{primary_email}"
end

# Update scalar profile fields on a lead
updated = client.leads.update(
  lead_id,
  title: "SVP of Sales",
  lead_status: "qualified"
)

# Add or merge contact channels (emails and phones)
client.leads.add_contact_channels(
  lead_id,
  emails: ["alex.rivera@acme.com"],
  phones: ["+1-555-0100"]
)

# Upsert a lead by email (updates scalar fields if matched, creates otherwise)
upserted = client.leads.upsert_by_email(
  "alex@acme.com",
  title: "CRO",
  company_name: "Acme Corp"
)

# Delete one or more leads
client.leads.delete(lead_id)
# Batch delete:
# client.leads.delete([lead_id_1, lead_id_2])
```

### Companies

```ruby
require "autotouch"

client = Autotouch::Client.new

# Create a company (numeric employee_count is automatically serialized as a string)
company = client.companies.create(
  name: "Acme Corp",
  domain: "acme.com",
  industry: "Software",
  employee_count: 120,
  city: "New York",
  country: "United States"
)
company_id = company["id"]

# Fetch a company by ID
fetched = client.companies.get(company_id)

# Query companies
page = client.companies.query(
  search: "acme.com",
  qualified_only: false,
  limit: 25
)
page.fetch("companies", []).each do |item|
  puts "#{item['id']} #{item['name']}"
end

# Update a company (domain cannot be changed via PATCH /companies/{id})
updated = client.companies.update(
  company_id,
  industry: "B2B SaaS",
  employee_count: "150"
)

# Delete one or more companies
client.companies.delete(company_id)
```

### Error Handling

```ruby
require "autotouch"

client = Autotouch::Client.new

begin
  client.auth.check
rescue Autotouch::AuthError => e
  # HTTP 401 — invalid, expired, or revoked API key
  warn "Authentication failed (#{e.status_code}): #{e.raw_message}"
rescue Autotouch::APIError => e
  # Any other HTTP 4xx/5xx API error
  warn "API error (#{e.status_code}): #{e.raw_message}"
rescue Autotouch::Error => e
  # Configuration, serialization, or network error
  warn "Autotouch error: #{e.message}"
end
```

### Custom HTTP Adapter

Inject any callable responding to `#call(method:, url:, headers:, body:, timeout:)` to plug in instrumentation, custom HTTP clients, or unit-test stubs:

```ruby
adapter = lambda do |method:, url:, headers:, body:, timeout:|
  {
    status: 200,
    headers: { "content-type" => "application/json" },
    body: '{"ok":true}'
  }
end

client = Autotouch::Client.new(api_key: "test-key", http_adapter: adapter)
client.auth.check
```

## API Reference

| Method | HTTP Endpoint | Description |
| --- | --- | --- |
| `client.auth.check` | `GET /auth/check` | Verify API key and inspect granted scopes |
| `client.leads.create(attributes)` | `POST /leads/` | Create a lead |
| `client.leads.get(lead_id)` | `GET /leads/{id}` | Fetch a lead by ID |
| `client.leads.update(lead_id, attributes)` | `PUT /leads/{id}` | Update scalar profile fields on a lead |
| `client.leads.add_contact_channels(lead_id, channels)` | `POST /leads/{id}/contact-channels` | Add or merge email and phone channels on a lead |
| `client.leads.query(params)` | `POST /leads/query` | Search, filter, and paginate leads |
| `client.leads.upsert_by_email(email, attributes)` | `POST /leads/query` + `PUT`/`POST` | Update matching lead by email or create a new lead |
| `client.leads.delete(lead_ids)` | `POST /leads/delete` | Delete one or more leads by ID |
| `client.companies.create(attributes)` | `POST /companies/` | Create a company |
| `client.companies.get(company_id, params)` | `GET /companies/{id}` | Fetch a company by ID |
| `client.companies.update(company_id, attributes)` | `PATCH /companies/{id}` | Update a company's fields (excluding `domain`) |
| `client.companies.query(params)` | `POST /companies/query` | Search, filter, and paginate companies |
| `client.companies.delete(company_ids)` | `POST /companies/delete` | Delete one or more companies by ID |

## Development

```bash
bundle install
bundle exec rake test
gem build --strict autotouch.gemspec
```

## Related Resources

- [Autotouch AI](https://www.autotouch.ai)
- [Autotouch App](https://app.autotouch.ai)
- [REST API Quickstart](https://www.autotouch.ai/docs/api/quickstart)
- [Autotouch Integrations](https://www.autotouch.ai/integrations) — two-way sync with Attio and HubSpot, plus Salesforce, Gmail, Outlook, LinkedIn, Instantly, Smartlead, and La Growth Machine.

## License

MIT — see [LICENSE](LICENSE).
