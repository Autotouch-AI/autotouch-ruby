# frozen_string_literal: true

require_relative "lib/autotouch/version"

Gem::Specification.new do |spec|
  spec.name = "autotouch"
  spec.version = Autotouch::VERSION
  spec.authors = ["Autotouch AI"]
  spec.email = ["nic@autotouch.ai"]

  spec.summary = "Official Ruby SDK for Autotouch AI — AI-first sales engagement platform."
  spec.description = "Autotouch is the AI-first sales engagement platform that brings all the right " \
                     "outbound context into one place for growing sales teams—account research, buying " \
                     "signals, verified emails and mobiles, multichannel sequences, a parallel dialer " \
                     "(up to 6 lines), and CRM history together, whether you automate outreach or keep " \
                     "rep approval in the loop. Zero-dependency Ruby client for the Autotouch REST API."
  spec.homepage = "https://www.autotouch.ai"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.1.0"

  spec.metadata["homepage_uri"] = "https://www.autotouch.ai"
  spec.metadata["documentation_uri"] = "https://www.autotouch.ai/docs/api/quickstart"
  spec.metadata["source_code_uri"] = "https://github.com/Autotouch-AI/autotouch-ruby"
  spec.metadata["bug_tracker_uri"] = "https://github.com/Autotouch-AI/autotouch-ruby/issues"
  spec.metadata["changelog_uri"] = "https://github.com/Autotouch-AI/autotouch-ruby/blob/main/CHANGELOG.md"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir.glob("{lib}/**/*", File::FNM_DOTMATCH).select { |f| File.file?(f) }.sort +
               %w[CHANGELOG.md LICENSE README.md]
  spec.require_paths = ["lib"]
end
