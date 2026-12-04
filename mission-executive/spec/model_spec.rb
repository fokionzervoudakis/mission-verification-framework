require_relative 'spec_helper'
require 'yaml'
require_relative 'prism_source'

# The hand-written constants of each model against the plan they stand for.
RSpec.describe 'models' do
  include PrismSource

  def endurances
    @endurances ||= YAML.safe_load_file("#{ROOT}/mission-executive/operations/asset_data.yaml")
                        .transform_values { |asset| asset.fetch('endurance') }
  end

  # The guard, as sorted conjuncts, of each command that counts an action down.
  def guards(model, id)
    model.scan(/^ *\[\w*\] *(.*?) *-> *\(d#{id}'=d#{id}-1\)/).flatten.map { |guard| guard.split(/ *& */).sort }
  end

  # The guard a plan calls for: the action's preconditions are over, the
  # action is not, and its owner has endurance left. A leading subject runs
  # on its own step, so an action of another asset waits for it through the
  # shared step rather than a guard.
  def planned_guard(plan, action, leading)
    id = action['id']
    assets = plan.fetch('Asset').values.flatten
    owner = ->(action_id) { assets.find { |asset| asset.fetch('actions', []).include?(action_id) } }
    preconditions = action.fetch('preconditions', []).reject do |precondition|
      leading.include?(precondition) && owner[precondition] != owner[id]
    end

    [*preconditions.map { |precondition| "d#{precondition}=0" }, "d#{id}>0", "e#{owner[id].fetch('id')}>0"].sort
  end

  # The ids of the actions a classification marks as leading subjects.
  def leading(operation)
    classification = YAML.safe_load_file("#{ROOT}/mission-executive/classifications/#{operation}.yaml")
    actions = classification.fetch('Action').values.flatten
    actions.select { |action| action['type'] == 'leading_subject' }.map { |action| action.fetch('id') }
  end

  # The ids of the actions a plan marks as a point of failure. The mark is a
  # YAML comment, so the plan is read as text.
  def failure_points(plan)
    id = nil
    plan.each_line.filter_map do |line|
      id = line[/- id: (\d+)/, 1]&.to_i || id
      id if line.include?('point of failure')
    end
  end

  # The constants a plan calls for: a duration or interval for each action
  # and an endurance for each asset.
  def planned(plan)
    actions = plan.fetch('Action').values.flatten.to_h do |action|
      action.key?('interval') ? ["i#{action['id']}", action['interval']] : ["max_d#{action['id']}", action['duration']]
    end
    assets = plan.fetch('Asset').flat_map do |type, list|
      list.map { |asset| ["max_e#{asset['id']}", asset.fetch('endurance', endurances.fetch(type))] }
    end

    actions.merge(assets.to_h)
  end

  # A model names the module of each action and asset after its type and id.
  def module_names(plan)
    plan.values.flat_map { |types| types.flat_map { |type, list| list.map { |item| "#{type}#{item['id']}" } } }
  end

  def primary_assets(classification)
    assets = classification.fetch('Asset', {}).values.flatten
    assets.filter_map { |asset| asset['id'] if asset['type'] == 'primary_asset' }
  end

  Dir["#{ROOT}/mission-executive/operations/operation_*.yaml"].each do |file|
    operation = File.basename(file, '.yaml')

    it "#{operation} action guards match the plan" do
      plan = YAML.safe_load_file(file)
      model = expand(File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0)))

      plan.fetch('Action').values.flatten.select { |action| action.key?('duration') }.each do |action|
        guards = guards(model, action['id'])

        expect(guards).not_to be_empty
        guards.each { |guard| expect(guard).to eq(planned_guard(plan, action, leading(operation))) }
      end
    end

    it "#{operation} model constants match the plan" do
      model = File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0))
      constants = model.scan(/^const int ((?:max_[de]|i)\d+) *= *(\d+);/).to_h { |name, value| [name, value.to_i] }

      expect(constants.sort).to eq(planned(YAML.safe_load_file(file)).sort)
    end

    it "#{operation} shared step is named after a primary asset" do
      steps = File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0)).scan(/\[asst(\d+)\]/).flatten.uniq.map(&:to_i)
      primary = primary_assets(YAML.safe_load_file("#{ROOT}/mission-executive/classifications/#{operation}.yaml"))

      if primary.empty?
        expect(steps).to be_empty
      else
        expect(steps.size).to eq(1)
        expect(primary).to include(steps.first)
      end
    end
  end

  it 'puts points of failure on the same actions' do
    Dir["#{ROOT}/mission-executive/operations/operation_*.yaml"].each do |file|
      operation = File.basename(file, '.yaml')
      model = File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0))
      marked = model.scan(/^const int max_d(\d+)\b.*point of failure/).flatten.map(&:to_i)

      expect(marked).to eq(failure_points(File.read(file))), operation
    end
  end

  Dir["#{ROOT}/mission-executive/operations/operation_*.yaml"].each do |file|
    operation = File.basename(file, '.yaml')

    it "#{operation} counters start from their constants" do
      model = expand(File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0)))
      constants = planned(YAML.safe_load_file(file)).keys.grep(/^max_/)

      expect(model.scan(/^ *([de]\d+) *: *\[0\.\.(\w+)\] *init +(\w+);/).sort)
        .to eq(constants.map { |constant| [constant.delete_prefix('max_'), constant, constant] }.sort)
    end

    it "#{operation} modules are named after the plan" do
      model = expand(File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0)))

      expect(module_names(YAML.safe_load_file(file)) - model.scan(/^module (\w+)/).flatten).to be_empty
    end
  end

  # just verify writes one row per property; a property changed since the last
  # run shows up here. A changed model does not.
  it 'has prism results for the properties of every model' do
    properties = Dir["#{ROOT}/models/*/*.pctl"].flat_map do |pctl|
      File.readlines(pctl, chomp: true).map { |property| [File.basename(pctl, '.pctl'), property] }
    end
    rows = File.read("#{ROOT}/data/model-results.csv").scan(/^(\w+),"(.*?)",/)

    expect((properties - rows) + (rows - properties)).to be_empty
  end
end
