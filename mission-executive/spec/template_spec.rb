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

  # Templates print endurance and durations as numbers, where models name them
  # with max_ constants.
  def expect_commands_in_model(template, operation)
    model = commands(maxima(expand(File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0)))))

    generated = commands(generate(template, operation))
    expect(generated).not_to be_empty

    expect(generated - model).to be_empty
  end

  def expect_properties_in_model(template, operation)
    generated = conjuncts(generate(template, operation))
    expect(generated).not_to be_empty

    expect(generated - model_conjuncts(operation)).to be_empty
  end

  def model_conjuncts(operation)
    conjuncts(File.read(Dir["#{ROOT}/models/*/#{operation}.pctl"].fetch(0)))
  end

  def generate(template, operation)
    generated, status = Open3.capture2(template, operation)
    expect(status).to be_success

    generated
  end

  # The guarded commands in PRISM source, without comments, alignment or
  # parentheses around a lone variable.
  def commands(source)
    source.lines.map { |line| line.sub(%r{//.*}, '').gsub(/\((\w+)\)/, '\\1').squeeze(' ').strip }.grep(/\A\[/)
  end

  # PRISM source with each max_ constant replaced by its value.
  def maxima(source)
    source.scan(/^const int (max_\w+) *= *(\d+);/).reduce(source) do |text, (name, value)|
      text.gsub(/\b#{name}\b/, value)
    end
  end

  # The conjuncts of the "P=? [ F a & b ]" properties in PRISM source.
  def conjuncts(source)
    source.scan(/^P=\? \[ F (.*) \]$/).flatten.flat_map { |property| property.split(' & ') }
  end

  vulnerable.each do |operation|
    it "#{operation} survivability commands match the model" do
      expect_commands_in_model "#{ROOT}/mission-executive/survivability_template.rb", operation
    end

    it "#{operation} survivability property matches the model" do
      expect_properties_in_model "#{ROOT}/mission-executive/survivability_template.rb", operation
    end
  end

  traffic.each do |operation|
    it "#{operation} traffic surveillance commands match the model" do
      expect_commands_in_model "#{ROOT}/mission-executive/traffic_template.rb", operation
    end

    next unless operation == 'operation_5b'

    it "#{operation} traffic surveillance properties match the model" do
      expect_properties_in_model "#{ROOT}/mission-executive/traffic_template.rb", operation
    end
  end

  Dir["#{ROOT}/mission-executive/operations/operation_*.yaml"].each do |file|
    operation = File.basename(file, '.yaml')

    it "#{operation} model property is generated" do
      templates = ["#{ROOT}/mission-executive/property_template.rb"]
      templates.push("#{ROOT}/mission-executive/survivability_template.rb") if vulnerable.include?(operation)
      templates.push("#{ROOT}/mission-executive/traffic_template.rb") if traffic.include?(operation)
      generated = templates.flat_map { |template| conjuncts(generate(template, operation)) }

      expect(model_conjuncts(operation) - generated).to eq(ungenerated.fetch(operation, []))
    end

    it "#{operation} asset commands match the model" do
      expect_commands_in_model "#{ROOT}/mission-executive/asset_template.rb", operation
    end

    it "#{operation} property matches the model" do
      expect_properties_in_model "#{ROOT}/mission-executive/property_template.rb", operation
    end
  end
end
