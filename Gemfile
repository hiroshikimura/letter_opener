source "https://rubygems.org"
gemspec

if Gem::Version.new(RUBY_VERSION) >= Gem::Version.new("3.1")
  gem "net-imap", require: false
  gem "net-pop", require: false
  gem "net-smtp", require: false
end

gem "rake"

# Optional dependencies for storage adapters (development/testing)
gem "redis", "~> 5.0", require: false
gem "activerecord", "~> 7.0", require: false
gem "sqlite3", "~> 1.4", require: false
