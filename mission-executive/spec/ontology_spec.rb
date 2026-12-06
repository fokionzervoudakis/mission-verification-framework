require_relative 'spec_helper'
require 'yaml'

# The ontology values that the classifications and models repeat.
RSpec.describe 'ontology' do
  tactical = File.read("#{ROOT}/ontology/complex_tactical_missions.owl")
  traffic = File.read("#{ROOT}/ontology/complex_traffic_surveillance_missions.owl")
  classes = File.read("#{ROOT}/ontology/classification_rules.owl")
  rules = Dir["#{ROOT}/prolog-kb/*_rules.pl"].map { |file| File.read(file) }.join("\n")

  # The probability of each move between speeds (0 minimum, 1 nominal, 2
  # nominal exceeded), by the ontology property that sets it.
  moves = { 'approachesMinimumSpeed' => [1, 0], 'exceedsMinimumSpeed' => [0, 1], 'exceedsNominalSpeed' => [1, 2] }

  def rule_name(klass)
    klass.gsub(/(?<!^)([A-Z])/, '_\1').downcase
  end

  def vulnerable_assets(classification)
    YAML.safe_load_file(classification).fetch('Asset', {}).values.flatten.select { |asset| asset.key?('vulnerability') }
  end

  def numbers(source, pattern)
    source.scan(pattern).flatten.map(&:to_f)
  end

  # The value an ontology asserts for a named individual.
  def value(ontology, individual)
    ontology[%r{##{individual}"/>\s*<Literal[^>]*>([\d.]+)}, 1].to_f
  end

  # The bound an ontology sets on a data property of a class.
  def restriction(ontology, klass, property)
    restriction = %r{<Class IRI="##{klass}"/>\s*<DataSomeValuesFrom>\s*<DataProperty IRI="##{property}"/>}
    ontology[/#{restriction}.*?<Literal[^>]*>([\d.]+)/m, 1].to_f
  end

  # The ontology sets the vulnerability and risk threshold of each level; the
  # classification of a tactical asset and its model repeat one level.
  it 'matches the vulnerabilities in the classifications and models' do
    levels = %w[Low High].map do |level|
      [value(tactical, "#{level}Vulnerability"), value(tactical, "#{level}RiskAcceptabilityFactor")]
    end

    Dir["#{ROOT}/mission-executive/classifications/operation_*.yaml"].each do |file|
      operation = File.basename(file, '.yaml')
      model = File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0))
      properties = File.read(Dir["#{ROOT}/models/*/#{operation}.pctl"].fetch(0))

      vulnerable_assets(file).each do |asset|
        id = asset.fetch('id')

        expect(levels).to include([asset['vulnerability'], asset['raf']]), operation
        expect(numbers(model, /([\d.]+):\(a#{id}d'=true\)/).uniq).to eq([asset['vulnerability']]), operation
        expect(numbers(properties, /raf#{id}>([\d.]+)/)).to eq([asset['raf']]), operation
      end
    end
  end

  # The ontology sets the interval calibration factor and speed probabilities
  # of each freeway section; the operation_5b model repeats them.
  it 'matches the freeway sections in the operation_5b model' do
    model = File.read("#{ROOT}/models/operation_5/operation_5b.pm")
    sections = model.scan(%r{^module FreewaySection(\d+) // (low|high) speed freeway section$})

    expect(sections.size).to eq(2)
    sections.each do |section, speed|
      level = speed.capitalize
      lidar = model[/mod\(d\d+, ci(\d+)\)=0 .* spd#{section}=2 ->/, 1]
      factor = numbers(model, /^const int icf#{lidar} = (\d+);/)

      expect(factor).to eq([value(traffic, "#{level}IntervalCalibrationFactor")])
      moves.each_pair do |property, (from, to)|
        probability = numbers(model, /spd#{section}=#{from} ->.*? ([\d.]+):\(spd#{section}'=#{to}\)/)

        expect(probability).to eq([restriction(traffic, "#{level}SpeedFreewaySection", property)]), property
      end
    end
  end

  # The traffic surveillance template reads them from the classification.
  it 'matches the freeway sections in the operation_5b classification' do
    classification = YAML.safe_load_file("#{ROOT}/mission-executive/classifications/operation_5b.yaml")
    lidar_actions = classification.dig('Action', 'LidarAction')

    expect(lidar_actions.size).to eq(2)
    lidar_actions.each do |lidar|
      level = lidar.fetch('speed').capitalize

      expect(lidar.fetch('interval_calibration_factor')).to eq(value(traffic, "#{level}IntervalCalibrationFactor"))
      moves.each_key do |property|
        expect(lidar.fetch(rule_name(property))).to eq(restriction(traffic, "#{level}SpeedFreewaySection", property))
      end
    end
  end

  # Each class of the classification ontology is a Prolog rule of the same
  # name, and each rule marked as an OWL class is one of them.
  it 'matches its classes to the prolog rules' do
    names = classes.scan(%r{<Declaration>\s*<Class IRI="#(\w+)"/>}).flatten.map { |name| rule_name(name) }
    marked = rules.scan(%r{^/\* OWL defined class \*/\n(\w+)\(}).flatten

    expect(names.reject { |name| rules.match?(/^#{name}\(\w+\) :-/) }).to be_empty
    expect(marked - names).to be_empty
  end

  # A class defined as the intersection of named classes is a rule that calls
  # each of them, and nothing else, on its own argument.
  it 'matches its class intersections to the prolog rules' do
    named = '<Class IRI="#(\w+)"/>'
    intersections = classes.scan(%r{#{named}\s*<ObjectIntersectionOf>((?:\s*#{named})+)\s*</ObjectIntersectionOf>})

    expect(intersections).not_to be_empty
    intersections.each do |name, members|
      variable, body = rules.match(/^#{rule_name(name)}\((\w+)\) :-\n(.*?)\.$/m)&.captures
      expected = members.scan(/#(\w+)/).flatten.map { |member| "#{rule_name(member)}(#{variable})" }

      expect(body.to_s.split(',').map(&:strip).sort).to eq(expected.sort), name
    end
  end
end
