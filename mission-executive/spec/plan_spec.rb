require_relative 'spec_helper'
require 'open3'
require 'tempfile'
require 'yaml'

RSpec.describe 'plans' do
  def schema
    "#{ROOT}/mission-executive/operations/schema.yaml"
  end

  # The ontology properties that repeat a plan, by the plan key they repeat.
  def properties
    { 'actions' => 'hasAction', 'preconditions' => 'hasPrecondition', 'concurrencies' => 'isConcurrentWith' }
  end

  # What kwalify prints for the given plans. bundle finds the Gemfile from the
  # working directory unless told where it is.
  def kwalify(*plans)
    Open3.capture2({ 'BUNDLE_GEMFILE' => "#{ROOT}/Gemfile" }, 'bundle', 'exec', 'kwalify', '-lf', schema, *plans)
  end

  def plan_facts(operation)
    plan = YAML.safe_load_file("#{ROOT}/mission-executive/operations/#{operation}.yaml")
    named = ->(types) { types.flat_map { |type, items| items.map { |item| ["#{type}#{item.fetch('id')}", item] } } }
    actions = named[plan.fetch('Action')].to_h { |name, action| [action.fetch('id'), name] }

    (named[plan.fetch('Action')] + named[plan.fetch('Asset')]).flat_map do |name, item|
      [name] + properties.flat_map do |key, property|
        item.fetch(key, []).map { |id| "#{property} #{name} #{actions.fetch(id)}" }
      end
    end
  end

  # A mission ontology adds to the ones it imports.
  def ontology_facts(operation)
    source = File.read("#{ROOT}/ontology/#{operation}.owl")
    types = YAML.safe_load_file(schema).fetch('mapping').values.flat_map { |kind| kind.fetch('mapping').keys }
    individual = '<NamedIndividual IRI="[^"]*#(\w+)"/>'
    individuals = source.scan(%r{<Class IRI="[^"]*#(\w+)"/>\s*#{individual}})
    assertions = source.scan(%r{<ObjectProperty IRI="[^"]*#(\w+)"/>\s*#{individual}\s*#{individual}})

    individuals.filter_map { |type, name| name if types.include?(type) } +
      assertions.filter_map { |assertion| assertion.join(' ') if properties.value?(assertion.first) } +
      source.scan(%r{<Import>.*/(operation_\w+)\.owl</Import>}).flatten.flat_map { |import| ontology_facts(import) }
  end

  it 'matches every plan to the schema' do
    plans = Dir["#{ROOT}/mission-executive/operations/operation_*.yaml"]
    output, status = kwalify(*plans)
    expect(status).to be_success

    # kwalify exits 0 for a plan that breaks the schema
    expect(output.lines).to eq(plans.map { |plan| "#{plan}#0: valid.\n" })
  end

  # An action with no duration never completes; a zero interval divides by zero.
  { 'duration: 30' => 'duration: 0', 'interval: 5' => 'interval: 0' }.each_pair do |valid, invalid|
    it "rejects #{invalid} by the schema" do
      Tempfile.create(%w[plan .yaml]) do |file|
        file.write(File.read("#{ROOT}/mission-executive/operations/operation_5a.yaml").sub(valid, invalid))
        file.flush
        output, = kwalify(file.path)

        expect(output).to match(/#0: INVALID\n.*too small/)
      end
    end
  end

  # A plan may give an asset its own endurance, up to the limit of its type.
  # An asset with no endurance never runs out of it.
  { 'endurance: 100' => /#0: valid\.\n/,
    'endurance: 121' => /#0: INVALID\n.*too large/,
    'endurance: 0' => /#0: INVALID\n.*too small/ }.each_pair do |endurance, result|
    it "checks an asset #{endurance} by the schema" do
      Tempfile.create(%w[plan .yaml]) do |file|
        plan = File.read("#{ROOT}/mission-executive/operations/operation_5a.yaml")
        file.write(plan.sub("    - id: 1\n      actions:", "    - id: 1\n      #{endurance}\n      actions:"))
        file.flush
        output, = kwalify(file.path)

        expect(output).to match(result)
      end
    end
  end

  # The ontology sets the endurance limit of each asset type; the defaults
  # and the schema repeat it.
  it 'matches the endurance limits to the ontology' do
    ontology = File.read("#{ROOT}/ontology/complex_missions.owl")
    limits = YAML.safe_load_file(schema).dig('mapping', 'Asset', 'mapping')

    YAML.safe_load_file("#{ROOT}/mission-executive/operations/asset_data.yaml").each_pair do |type, asset|
      restriction = %r{<Class IRI="##{type}"/>\s*<DataSomeValuesFrom>\s*<DataProperty IRI="#hasEnduranceInSeconds"/>}
      limit = ontology[/#{restriction}.*?<Literal[^>]*>(\d+)/m, 1]

      expect(asset.fetch('endurance')).to eq(limit.to_i)
      expect(limits.dig(type, 'sequence', 0, 'mapping', 'endurance', 'range', 'max')).to eq(limit.to_i)
    end
  end

  # The ontology of a mission names each asset and action after its type and
  # id in the plan. Some ontology files have no plan of their own.
  Dir["#{ROOT}/ontology/operation_*.owl"].each do |file|
    operation = File.basename(file, '.owl')
    next unless File.exist?("#{ROOT}/mission-executive/operations/#{operation}.yaml")

    it "matches the #{operation} ontology to its plan" do
      expect(ontology_facts(operation).sort).to eq(plan_facts(operation).sort)
    end
  end
end
