require_relative 'spec_helper'
require_relative 'prism_source'

# The generator must print the right code: the same as the models and their properties.
RSpec.describe 'templates' do
  include PrismSource

  # Run each template once for all missions, and sort its lines by mission.
  before(:all) do
    @generated = Hash.new('')

    Dir["#{ROOT}/mission-executive/*_template.rb"].each do |template|
      operation = nil

      `#{template}`.lines.each do |line|
        # A heading names the mission: "asset modules for operation_1a..." -> "operation_1a"
        operation = line.split.last.delete('.') if line.end_with?("...\n")
        @generated[operation] += line
      end
    end
  end

  # The sorted lines of code, without comments, spaces and the headings
  # the templates print.
  def code(source)
    lines = source.lines.map { |line| line.strip.split('//').first.to_s.delete(' ') }
    lines.reject { |line| line.empty? || line.start_with?('==', '--') || line.end_with?('...') }.sort
  end

  Dir["#{ROOT}/models/*/*.pm"].each do |file|
    operation = File.basename(file, '.pm')

    it "generates #{operation}" do
      model = File.read(file)
      properties = File.read(file.sub('.pm', '.pctl'))

      expect(code(@generated[operation])).to eq(code("#{expand(model)}\n#{properties}"))
    end
  end
end
