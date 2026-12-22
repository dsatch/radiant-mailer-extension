source "https://rubygems.org"

gemspec name: "radiant_mailer"

# Radiant on Rails 8, from the fork's integration branch (upstream rails8
# plus the fork's open pull requests). Radiant isn't on rubygems.org as a
# Rails 8 gem yet.
gem "radiant", github: "dsatch/radiant", branch: "integration"
# The tests check that the reader extension's members-only pages stay so.
gem "radiant_layouts", github: "dsatch/radiant-share-layouts-extension", branch: "rails8"
gem "radiant_reader", github: "dsatch/radiant-reader-extension", branch: "rails8"
gem "sqlite3", ">= 2.1"

gem "minitest", "~> 5.25"
gem "rake"
