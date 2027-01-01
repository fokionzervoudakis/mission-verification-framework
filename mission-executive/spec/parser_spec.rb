require_relative 'spec_helper'
require 'tempfile'

# The saved metrics must be what the parser counts now.
RSpec.describe 'parser' do
  it 'matches the saved metrics' do
    Tempfile.create('mission-metrics') do |file|
      expect(system("#{ROOT}/parser/metrics.rb", file.path)).to be(true)

      expect(file.read).to eq(File.read("#{ROOT}/data/mission-metrics.csv"))
    end
  end
end
