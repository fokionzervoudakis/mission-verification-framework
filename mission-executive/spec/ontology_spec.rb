require_relative 'spec_helper'
require 'yaml'

# The siblings and threatened drones must be right: the same as the ontology gives them.
RSpec.describe 'ontology' do
  Dir["#{ROOT}/data/ontology-output/operation_*.txt"].each do |file|
    operation = File.basename(file, '.txt')

    it "classifies #{operation} as the ontology does" do
      output = File.read(file)
      classification = YAML.load_file("#{ROOT}/mission-executive/classifications/#{operation}.yaml")

      # "hasSibling: HoverAction3, TraversePathSegmentAction4" -> [3, 4]
      siblings = output.scan(/hasSibling: (.*)/).flatten.map { |names| names.scan(/\d+/).map(&:to_i) }
      photos = classification['Action'].fetch('PhotoSurveillanceAction', [])

      expect(photos.map { |photo| photo['siblings'] }).to eq(siblings)

      # "Hummingbird2: Asset, ..., ThreatenedAsset" -> 2
      threatened = output.scan(/^\D+(\d+):.*ThreatenedAsset/).flatten.map(&:to_i)
      drones = classification.fetch('Asset', {}).values.flatten.select { |drone| drone['vulnerability'] }

      expect(drones.map { |drone| drone['id'] }).to eq(threatened)
    end
  end
end
