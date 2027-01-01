require_relative 'spec_helper'
require_relative '../op_loader'

# Loads a plan given as a hash instead of a file.
class PlanLoader < OpLoader
  def read_file(file, dir = :operations)
    file.is_a?(Hash) ? file : super
  end
end

# The loader must reject bad plans: with an error that names the problem.
RSpec.describe 'loader' do
  it 'rejects a plan that breaks the schema' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 0 }] },
             'Asset' => { 'Hummingbird' => [{ 'id' => 1, 'actions' => [1] }] } }

    expect { PlanLoader.new(plan) }.to raise_error(ArgumentError, /too small/)
  end

  it 'rejects an action id reused across types' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }],
                           'PhotoSurveillanceAction' => [{ 'id' => 1, 'duration' => 5 }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }] } }

    expect { PlanLoader.new(plan) }.to raise_error(ArgumentError, 'duplicate action id: 1')
  end

  it 'rejects an asset id reused across types' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }, { 'id' => 2, 'duration' => 5 }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }],
                          'Hummingbird' => [{ 'id' => 1, 'actions' => [2] }] } }

    expect { PlanLoader.new(plan) }.to raise_error(ArgumentError, 'duplicate asset id: 1')
  end

  it 'rejects an action owned by zero assets' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }, { 'id' => 2, 'duration' => 5 }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }] } }

    expect { PlanLoader.new(plan) }.to raise_error(ArgumentError, 'action 2 belongs to no asset')
  end

  it 'rejects an action owned by two assets' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }],
                          'Hummingbird' => [{ 'id' => 2, 'actions' => [1] }] } }

    expect { PlanLoader.new(plan) }.to raise_error(ArgumentError, 'action 1 belongs to assets 1 and 2')
  end

  it 'rejects an asset with an unknown action' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1, 9] }] } }

    expect { PlanLoader.new(plan) }.to raise_error(ArgumentError, 'asset 1 refers to unknown action 9')
  end

  it 'rejects a lidar action owned by an asset' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }],
                           'LidarAction' => [{ 'id' => 2, 'interval' => 5, 'concurrencies' => [1] }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1, 2] }] } }

    expect { PlanLoader.new(plan) }.to raise_error(ArgumentError, 'asset 1 cannot own action 2')
  end

  it 'rejects a precondition on an unknown action' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5, 'preconditions' => [9] }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }] } }

    expect { PlanLoader.new(plan) }.to raise_error(ArgumentError, 'action 1 refers to unknown action 9')
  end

  it 'rejects a precondition on a lidar action' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 },
                                             { 'id' => 3, 'duration' => 5, 'preconditions' => [2] }],
                           'LidarAction' => [{ 'id' => 2, 'interval' => 5, 'concurrencies' => [1] }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1, 3] }] } }

    expect { PlanLoader.new(plan) }.to raise_error(ArgumentError, 'action 2 cannot be a precondition')
  end

  it 'rejects a concurrency with an unknown action' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }],
                           'LidarAction' => [{ 'id' => 2, 'interval' => 5, 'concurrencies' => [9] }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }] } }

    expect { PlanLoader.new(plan) }.to raise_error(ArgumentError, 'action 2 refers to unknown action 9')
  end

  it 'rejects a concurrency with a non-hover action' do
    plan = { 'Action' => { 'TraversePathSegmentAction' => [{ 'id' => 1, 'duration' => 5 }],
                           'LidarAction' => [{ 'id' => 2, 'interval' => 5, 'concurrencies' => [1] }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }] } }

    expect { PlanLoader.new(plan) }.to raise_error(ArgumentError, 'action 1 takes no concurrencies')
  end

  it 'accepts an asset with its own endurance' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }, { 'id' => 2, 'duration' => 5 }] },
             'Asset' => { 'Hummingbird' => [{ 'id' => 1, 'endurance' => 4, 'actions' => [1] },
                                            { 'id' => 2, 'actions' => [2] }] } }

    expect(PlanLoader.new(plan).assets.map(&:endurance)).to eq([4, 120])
  end
end
