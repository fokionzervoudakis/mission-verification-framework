ROOT = File.expand_path('../..', __dir__)

# SimpleCov must start before the code it measures is loaded.
require 'simplecov'
SimpleCov.start do
  root ROOT
  skip '/spec/'
end

require 'rspec'
