require_relative 'spec_helper'
require 'open3'
require_relative 'prism_source'

RSpec.describe 'templates' do
  include PrismSource

  # Operations whose assets carry a vulnerability, and so get survivability constructs.
  vulnerable = %w[operation_4b operation_4c operation_4d operation_4e operation_4f operation_A]

  # Operations with lidar actions, and so traffic surveillance constructs. Only
  # lidar actions that monitor a freeway section (operation_5b) get properties.
  traffic = %w[operation_5a operation_5b]

  # Model conjuncts no template generates: the series 3 sensor actions.
  ungenerated = {
    %w[3a 3b 3c 3d] => ['d2=0'],
    %w[3e 3f 3g 3h 3i 3j] => ['d3=0'],
    %w[3k 3l 3m 3n 3o 3p 3q 3r] => ['d4=0']
  }.flat_map { |ids, conjuncts| ids.map { |id| ["operation_#{id}", conjuncts] } }.to_h

  # The templates that print constructs for an operation.
  templates = lambda do |operation|
    names = %w[asset action property]
    names.push('survivability') if vulnerable.include?(operation)
    names.push('traffic') if traffic.include?(operation)
    names.map { |name| "#{ROOT}/mission-executive/#{name}_template.rb" }
  end

  def model_conjuncts(operation)
    conjuncts(File.read(Dir["#{ROOT}/models/*/#{operation}.pctl"].fetch(0)))
  end

  # Each template runs once per operation; the tests share its output.
  outputs = {}

  define_method(:generate) do |template, operation|
    outputs[[template, operation]] ||= begin
      generated, status = Open3.capture2(template, operation)
      expect(status).to be_success

      generated
    end
  end

  # The lines of PRISM source, without comments, alignment, properties, the
  # headings the templates print or parentheses around a lone variable.
  def constructs(source)
    lines = source.lines.map { |line| line.sub(%r{//.*}, '').gsub(/\((\w+)\)/, '\\1').squeeze(' ').strip }
    lines.grep_v(/\A(P=\?|[=-]+\z|.* for operation_\w+\.\.\.\z|\z)/)
  end

  # PRISM source with each max_ constant replaced by its value. Templates print
  # endurance and durations as numbers, where models name them with constants.
  def maxima(source)
    source.scan(/^const int (max_\w+) *= *(\d+);/).reduce(source) do |text, (name, value)|
      text.gsub(/\b#{name}\b/, value)
    end
  end

  # The conjuncts of the "P=? [ F a & b ]" properties in PRISM source.
  def conjuncts(source)
    source.scan(/^P=\? \[ F (.*) \]$/).flatten.flat_map { |property| property.split(' & ') }
  end

  # The commands that let a hover or traverse action wait, by module.
  def waiting_commands(source)
    source.scan(/^module ((?:Hover|TraversePathSegment)Action\d+)$(.*?)^endmodule/m).to_h do |name, body|
      [name, constructs(body).grep(/\A\[\w+\] d\d+>0( \| d\d+>0)* -> true;\z/)]
    end
  end

  Dir["#{ROOT}/mission-executive/operations/operation_*.yaml"].each do |file|
    operation = File.basename(file, '.yaml')

    it "#{operation} model property is generated" do
      generated = templates[operation].flat_map { |template| conjuncts(generate(template, operation)) }

      expect(model_conjuncts(operation) - generated).to eq(ungenerated.fetch(operation, []))
    end

    it "#{operation} model properties are generated whole", unless: ungenerated.include?(operation) do
      model = File.read(Dir["#{ROOT}/models/*/#{operation}.pctl"].fetch(0)).scan(/^P=\?.*$/)
      generated = templates[operation].flat_map { |template| generate(template, operation).scan(/^P=\?.*$/) }

      expect(generated).to match_array(model)
    end

    it "#{operation} model type is generated" do
      model = constructs(File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0))).first
      generated = constructs(generate("#{ROOT}/mission-executive/asset_template.rb", operation)).first

      expect(generated).to eq(model)
    end

    it "#{operation} waiting commands are generated" do
      model = expand(File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0)))
      generated = generate("#{ROOT}/mission-executive/action_template.rb", operation)

      expect(waiting_commands(generated)).to eq(waiting_commands(model))
    end

    it "#{operation} model has every line the templates print" do
      model = constructs(maxima(expand(File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0)))))

      templates[operation].each do |template|
        generated = generate(template, operation)
        expect(constructs(generated) + conjuncts(generated)).not_to be_empty

        expect(constructs(generated) - model).to be_empty
        expect(conjuncts(generated) - model_conjuncts(operation)).to be_empty
      end
    end
  end
end
