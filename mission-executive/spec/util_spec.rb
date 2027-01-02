require_relative 'spec_helper'
require_relative '../util'

# The scripts must run the right missions: the ones named on the command line.
RSpec.describe 'command line' do
  # The missions the scripts run for the given arguments.
  def operations(*args)
    stub_const('ARGV', args)
    [].tap { |operations| execute { |operation| operations.push(operation) } }
  end

  it 'selects every mission for filter alone' do
    expect(operations('filter')).to eq(operations)
  end

  # The schema is in the same folder as the missions, but is not one.
  it 'rejects a name that is not a mission' do
    %w[nope schema].each do |name|
      expect { expect { operations(name) }.to raise_error(SystemExit) }
        .to output("unknown operation: #{name}\n").to_stderr
    end
  end
end
