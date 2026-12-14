# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - 2026-12-14

### Added

- Initial release of the official `autotouch` Ruby gem with zero external runtime dependencies (pure Ruby stdlib `net/http`, `json`, and `uri`).
- `Autotouch::Client` with API key authentication (`AUTOTOUCH_API_KEY` or `api_key:`), configurable `base_url:` and `timeout:`, and injectable `http_adapter:`.
- `Autotouch::Error`, `Autotouch::APIError`, and `Autotouch::AuthError` (HTTP 401) exception hierarchy.
- `client.auth.check` (`GET /auth/check`).
- `client.leads` resource: `create`, `get`, `update`, `add_contact_channels`, `query`, `upsert_by_email`, and `delete`.
- `client.companies` resource: `create`, `get`, `update`, `query`, and `delete`.
