require_relative 'spec_helper'
require 'open3'
require 'tmpdir'
require 'timeout'

require_relative '../mission'

RSpec.describe Mission do
  # Stands in for a concurrent action, counting how often it is driven.
  let(:concurrency) do
    Class.new do
      attr_reader :executions

      def initialize
        @executions = 0
      end

      def execute
        @executions += 1
      end
    end.new
  end

  # The operations the scripts would run for the given command-line arguments.
  def operations(*args)
    argv = ARGV.dup
    ARGV.replace(args)
    [].tap { |operations| execute { |operation| operations.push(operation) } }
  ensure
    ARGV.replace(argv)
  end

  Dir["#{ROOT}/mission-executive/operations/operation_*.yaml"].each do |file|
    operation = File.basename(file, '.yaml')

    it "runs #{operation} to an end" do
      assets = OpLoader.new(operation).assets
      Timeout.timeout(10) { described_class.execute(assets) }

      expect(assets.none?(&:started?) || assets.any?(&:stalled?)).to be(true)
    end
  end

  it 'makes an action wait for every precondition' do
    action = Action.new(3, 1)
    preconditions = [Action.new(1, 1), Action.new(2, 1)]
    preconditions.each { |precondition| action.add_precondition(precondition) }

    preconditions.first.execute
    preconditions.first.notify
    action.execute
    expect(action).not_to be_completed

    preconditions.last.execute
    preconditions.last.notify
    action.execute
    expect(action).to be_completed
  end

  it 'releases every dependent of a completed action' do
    precondition = Action.new(1, 1)
    dependents = [Action.new(2, 1), Action.new(3, 1), Action.new(4, 1)]
    dependents.each { |dependent| dependent.add_precondition(precondition) }

    precondition.execute
    precondition.notify
    dependents.each(&:execute)

    expect(dependents).to all(be_completed)
  end

  it 'drives the concurrencies of a hover action only once it is ready' do
    precondition = Action.new(1, 1)
    hover = HoverAction.new(2, 3)
    hover.add_precondition(precondition)
    hover.add_concurrency(concurrency)

    hover.execute
    expect(concurrency.executions).to eq(0)

    precondition.execute
    precondition.notify
    3.times { hover.execute }

    expect(concurrency.executions).to eq(3)
  end

  it 'keeps the turn of an action when the one before it completes' do
    asset = Class.new(Asset) { self.endurance = 2 }.new(1)
    actions = [Action.new(1, 1), Action.new(2, 2)]
    actions.each { |action| asset.add_action(action) }

    described_class.execute([asset])

    expect(actions).to all(be_completed)
  end

  it 'lets the scripts find their plans from any directory' do
    output, status = Open3.capture2("#{ROOT}/mission-executive/mission.rb", 'operation_1a', chdir: Dir.tmpdir)
    expect(status).to be_success

    expect(output).to eq("executing operation_1a...\n  all actions completed\n")
  end

  it 'selects every operation for filter alone' do
    expect(operations('filter')).to eq(operations)
  end

  it 'selects only the given operation for filter with an operation' do
    expect(operations('filter', 'operation_1a')).to eq(%w[operation_1a])
  end

  it 'aborts with a message on an unknown operation' do
    expect { expect { operations('nope') }.to raise_error(SystemExit) }
      .to output("unknown operation: nope\n").to_stderr
  end

  it 'does not take a support file for an operation' do
    expect { expect { operations('schema') }.to raise_error(SystemExit) }
      .to output("unknown operation: schema\n").to_stderr
  end
end
