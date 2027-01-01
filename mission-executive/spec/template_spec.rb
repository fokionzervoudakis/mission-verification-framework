require_relative 'spec_helper'
require_relative 'prism_source'

# The generator must print the same code as the models and their properties.
RSpec.describe 'templates' do
  include PrismSource

  # The sorted lines of code, without comments, spaces, brackets and the
  # headings the templates print.
  def code(source)
    lines = source.lines.map { |line| line.strip.split('//').first.to_s.delete(' ()') }
    lines.reject { |line| line.empty? || line.start_with?('==', '--') || line.end_with?('...') }.sort
  end

  Dir["#{ROOT}/models/*/*.pm"].each do |file|
    operation = File.basename(file, '.pm')

    it "generates #{operation}" do
      model = File.read(file)
      properties = File.read(file.sub('.pm', '.pctl'))
      generated = Dir["#{ROOT}/mission-executive/*_template.rb"].map { |template| `#{template} #{operation}` }.join

      expect(code(generated)).to eq(code("#{expand(model)}\n#{properties}"))
    end
  end
end
