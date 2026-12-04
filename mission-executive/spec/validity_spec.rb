require_relative 'spec_helper'
require 'open3'

RSpec.describe 'validity rules' do
  # A "?- <goal>." query holds unless its line ends in "% false"; swipl
  # reports each query that does not hold as a warning naming its line.
  %w[existential_quantification_rules_test existential_quantification_rules_valid_test].each do |name|
    it "#{name} queries match the annotations" do
      file = "#{ROOT}/prolog-kb/#{name}.pl"
      annotated = File.readlines(file).each_with_index.select { |line, _index| line.match?(/^\?- .*% false$/) }
      _output, warnings, status = Open3.capture3('swipl', '--on-error=status', '-q', '-s', file, '-t', 'halt')
      expect(status).to be_success

      expect(warnings.scan(/^Warning: .*:(\d+):$/).flatten.map(&:to_i))
        .to eq(annotated.map { |_line, index| index + 1 })
    end
  end
end
