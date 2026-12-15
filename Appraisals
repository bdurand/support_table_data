# frozen_string_literal: true

appraise "activerecord_8.1" do
  gem "activerecord", "~> 8.1.0"
  gem "sqlite3", "~> 2.9.0"
end

appraise "activerecord_8.0" do
  gem "activerecord", "~> 8.0.0"
  gem "sqlite3", "~> 2.5.0"
end

appraise "activerecord_7.2" do
  gem "activerecord", "~> 7.0.0"
  gem "sqlite3", "~> 1.4.0"
  gem "concurrent-ruby", "1.3.4"
end

appraise "activerecord_7.1" do
  gem "activerecord", "~> 7.0.0"
  gem "sqlite3", "~> 1.4.0"
  gem "concurrent-ruby", "1.3.4"
end

appraise "activerecord_7.0" do
  gem "activerecord", "~> 7.0.0"
  gem "sqlite3", "~> 1.4.0"
  gem "concurrent-ruby", "1.3.4"
end

appraise "activerecord_6.1" do
  gem "activerecord", "~> 6.1.0"
  gem "sqlite3", "~> 1.4.0"
  gem "concurrent-ruby", "1.3.4"
end

# attribute_guard is an optional integration; make sure nothing requires it to be installed.
appraise "without_attribute_guard" do
  remove_gem "attribute_guard"
end
