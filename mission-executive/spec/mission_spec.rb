require_relative 'spec_helper'
require_relative '../mission'

# The executive must run missions correctly: with the same endurance and durations left at the end as in PRISM.
RSpec.describe 'missions' do
  Dir["#{ROOT}/mission-executive/operations/operation_*.yaml"].each do |file|
    operation = File.basename(file, '.yaml')

    it "runs #{operation} as PRISM does" do
      states = File.readlines("#{ROOT}/data/prism-output/#{operation}.sta", chomp: true)
      steps = File.readlines("#{ROOT}/data/prism-output/#{operation}.tra", chomp: true)

      # Each step is "from to probability". The mission ends in the state that
      # always leads back to itself: "0 0 1" -> "0"
      last_step = steps.map(&:split).find { |from, to, probability| from == to && probability == '1' }
      last_state = last_step.first

      # The second line names the values: "(e1,d1,d2)" -> ["e1", "d1", "d2"]
      names = states[1].delete('()').split(',')

      # Find the line of the last state: "0:(0,0,1)"
      line = states.find { |state| state.start_with?("#{last_state}:") }

      # Take its values: "0:(0,0,1)" -> ["0", "0", "1"]
      values = line.delete_prefix("#{last_state}:").delete('()').split(',')

      # Keep the endurances (e) and durations (d): [["e1", "0"], ["d1", "0"], ["d2", "1"]]
      prism = names.zip(values).select { |name, _value| name.start_with?('e', 'd') }

      # Turn them into numbers: { "e1" => 0, "d1" => 0, "d2" => 1 }
      prism = prism.to_h { |name, value| [name, value.to_i] }

      # Run the mission in Ruby
      loader = OpLoader.new(operation)
      Mission.execute(loader.assets)

      expect(loader.time_left).to eq(prism)
    end
  end
end
