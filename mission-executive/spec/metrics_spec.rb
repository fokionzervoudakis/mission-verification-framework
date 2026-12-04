require_relative 'spec_helper'
require 'tempfile'

RSpec.describe 'mission metrics' do
  it 'keeps the metrics csv up to date' do
    Tempfile.create('mission-metrics') do |file|
      expect(system("#{ROOT}/parser/metrics.rb", file.path)).to be(true)

      expect(file.read).to eq(File.read("#{ROOT}/data/mission-metrics.csv"))
    end
  end
end
