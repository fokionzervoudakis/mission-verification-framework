require_relative 'spec_helper'
require 'tempfile'

# The parser must calculate the right metrics: the same as the saved ones.
RSpec.describe 'parser' do
  it 'calculates the right metrics' do
    Tempfile.create('mission-metrics') do |file|
      expect(system("#{ROOT}/parser/metrics.rb", file.path)).to be(true)

      expect(file.read).to eq(File.read("#{ROOT}/data/mission-metrics.csv"))
    end
  end
end
