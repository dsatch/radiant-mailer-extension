require_relative "lib/radiant_mailer/version"

Gem::Specification.new do |spec|
  spec.name        = "radiant_mailer"
  spec.version     = RadiantMailer::VERSION
  spec.authors     = [ "Nathaniel Talbott", "Sean Cribbs", "Matt McCray", "Jim Gay", "John Muhl", "Benny Degezelle", "Andrew vonderLuft", "Dean Satchell" ]
  spec.homepage    = "https://github.com/dsatch/radiant-mailer-extension"
  spec.summary     = "Email forms for Radiant CMS."
  spec.description = "Contact and other forms on Radiant pages that send an email, on Rails 8."
  spec.license     = "MIT"

  spec.required_ruby_version = ">= 3.3"

  spec.metadata["homepage_uri"]    = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["app/**/*", "lib/radiant_mailer.rb", "lib/radiant_mailer/**/*", "LICENSE", "README.md"]
  end
end
