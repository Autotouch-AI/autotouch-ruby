# frozen_string_literal: true

require_relative "lib/autotouch/version"

Gem::Specification.new do |spec|
  spec.name = "autotouch"
  spec.version = Autotouch::VERSION
  spec.authors = ["Autotouch AI"]
  spec.email = ["nic@autotouch.ai"]

  spec.summary = "Official Ruby SDK for Autotouch AI — AI-first sales engagement platform."
  spec.description = "Autotouch is the AI-first sales engagement platform for growing sales teams. " \
                     "AI agents research accounts, find verified emails and mobiles, build sequences " \
                     "and queue parallel-dialer calls. Reps approve every email and message before " \
                     "it goes out, and have the conversations. This gem provides a zero-dependency " \
                     "Ruby client for the Autotouch REST API."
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
