require_relative 'spec_helper'
require 'open3'

require_relative '../mission'

# The executive against the model states that just states writes to
# data/model-states/.
RSpec.describe 'executive and models' do
  # The end states of a model: those with no step to another state.
  def end_states(sta)
    variables, *states = File.readlines(sta).drop(1).map { |line| line[/\((.*)\)/, 1].split(',') }
    steps = File.readlines(sta.sub('.sta', '.tra')).drop(2).map { |line| line.split.first(2) }
    moving = steps.reject { |from, to| from == to }.map { |from, _to| from.to_i }

    states.reject.with_index { |_state, index| moving.include?(index) }.map { |state| variables.zip(state).to_h }
  end

  # The actions a model leaves unfinished: those with duration left in an end
  # state.
  def unfinished(sta)
    end_states(sta).map do |state|
      durations = state.select { |name, value| name.match?(/^d\d+$/) && value.to_i.positive? }
      durations.keys.map { |name| name.delete('d').to_i }
    end.uniq
  end

  # The cells of each plan's row in docs/model-comparison.md.
  def table
    rows = File.readlines("#{ROOT}/docs/model-comparison.md").grep(/^\| operation_/)
    rows.map { |row| row.split('|').map(&:strip).drop(1) }
  end

  Dir["#{ROOT}/data/model-states/*.sta"].each do |sta|
    operation = File.basename(sta, '.sta')

    it "#{operation} leaves the same actions unfinished as the model" do
      loader = OpLoader.new(operation)
      Mission.execute(loader.assets)

      expect(unfinished(sta)).to eq([loader.unfinished])
    end
  end

  it 'has model states for every plan' do
    plans = Dir["#{ROOT}/mission-executive/operations/operation_*.yaml"].map { |file| File.basename(file, '.yaml') }

    expect(Dir["#{ROOT}/data/model-states/*.sta"].map { |sta| File.basename(sta, '.sta') }.sort).to eq(plans.sort)
  end

  it 'keeps the comparison table up to date' do
    output, = Open3.capture2("#{ROOT}/mission-executive/mission.rb")
    executive = table.to_h { |row| row.values_at(0, 4) }
    disagreeing = table.select { |row| row[5] == 'no' }.map(&:first)

    expect(executive).to eq(output.scan(/executing (\w+)\.\.\.\n  (.*)/).to_h)
    expect(disagreeing).to be_empty
  end

  # The table is edited by hand; its other columns come from the plans and
  # from the first property of each model in data/model-results.csv.
  it 'matches the comparison table to the plans and prism results' do
    results = File.read("#{ROOT}/data/model-results.csv").scan(/^(\w+),".*?",([\d.]+),([\d.]*),/).uniq(&:first)
    expected = results.map do |operation, succeeds, complete|
      plan = File.read("#{ROOT}/mission-executive/operations/#{operation}.yaml")
      mark = plan.include?('point of failure') ? 'point of failure' : ''
      [operation, mark, succeeds.to_f.round(4).to_s, complete.to_f.round(4).to_s]
    end

    expect(table.map { |row| row.first(4) }).to eq(expected)
    table.each do |row|
      expect(row[5]).to eq((row[3] == '1.0') == (row[4] == 'all actions completed') ? 'yes' : 'no'), row[0]
    end
  end
end
