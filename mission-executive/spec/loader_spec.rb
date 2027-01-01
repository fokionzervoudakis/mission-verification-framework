require_relative 'spec_helper'

require_relative '../mission'

RSpec.describe OpLoader do
  # Loads a plan given as a hash instead of an operation file.
  let(:plan_loader) do
    Class.new(OpLoader) do
      private

      def read_file(file, dir = :operations)
        file.is_a?(Hash) ? file : super
      end
    end
  end

  it 'replaces the default endurance of a type with the one in a plan' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }, { 'id' => 2, 'duration' => 5 }] },
             'Asset' => { 'Hummingbird' => [{ 'id' => 1, 'endurance' => 4, 'actions' => [1] },
                                            { 'id' => 2, 'actions' => [2] }] } }
    loader = plan_loader.new(plan)

    expect(loader.assets.map(&:endurance)).to eq([4, 120])

    Mission.execute(loader.assets)

    expect(loader.unfinished).to eq([1])
  end

  it 'rejects a plan that breaks the schema' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 0 }] },
             'Asset' => { 'Hummingbird' => [{ 'id' => 1, 'actions' => [1] }] } }

    expect { plan_loader.new(plan) }.to raise_error(ArgumentError, /too small/)
  end

  it 'rejects an action id reused across types' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }],
                           'PhotoSurveillanceAction' => [{ 'id' => 1, 'duration' => 5 }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }] } }

    expect { plan_loader.new(plan) }.to raise_error(ArgumentError, 'duplicate action id: 1')
  end

  it 'rejects an asset id reused across types' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }, { 'id' => 2, 'duration' => 5 }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }],
                          'Hummingbird' => [{ 'id' => 1, 'actions' => [2] }] } }

    expect { plan_loader.new(plan) }.to raise_error(ArgumentError, 'duplicate asset id: 1')
  end

  it 'rejects a lidar action owned by an asset' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }],
                           'LidarAction' => [{ 'id' => 2, 'interval' => 5, 'concurrencies' => [1] }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1, 2] }] } }

    expect { plan_loader.new(plan) }.to raise_error(ArgumentError, 'asset 1 cannot own action 2')
  end

  it 'rejects a concurrency with a non-hover action' do
    plan = { 'Action' => { 'TraversePathSegmentAction' => [{ 'id' => 1, 'duration' => 5 }],
                           'LidarAction' => [{ 'id' => 2, 'interval' => 5, 'concurrencies' => [1] }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }] } }

    expect { plan_loader.new(plan) }.to raise_error(ArgumentError, 'action 1 takes no concurrencies')
  end

  it 'rejects a precondition on a lidar action' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 },
                                             { 'id' => 3, 'duration' => 5, 'preconditions' => [2] }],
                           'LidarAction' => [{ 'id' => 2, 'interval' => 5, 'concurrencies' => [1] }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1, 3] }] } }

    expect { plan_loader.new(plan) }.to raise_error(ArgumentError, 'action 2 cannot be a precondition')
  end

  it 'rejects an action owned by two assets' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }],
                          'Hummingbird' => [{ 'id' => 2, 'actions' => [1] }] } }

    expect { plan_loader.new(plan) }.to raise_error(ArgumentError, 'action 1 belongs to assets 1 and 2')
  end

  it 'rejects an action owned by no asset' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }, { 'id' => 2, 'duration' => 5 }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }] } }

    expect { plan_loader.new(plan) }.to raise_error(ArgumentError, 'action 2 belongs to no asset')
  end

  it 'rejects an asset with an unknown action' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1, 9] }] } }

    expect { plan_loader.new(plan) }.to raise_error(ArgumentError, 'asset 1 refers to unknown action 9')
  end

  it 'rejects a precondition on an unknown action' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5, 'preconditions' => [9] }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }] } }

    expect { plan_loader.new(plan) }.to raise_error(ArgumentError, 'action 1 refers to unknown action 9')
  end

  it 'rejects a concurrency with an unknown action' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 }],
                           'LidarAction' => [{ 'id' => 2, 'interval' => 5, 'concurrencies' => [9] }] },
             'Asset' => { 'ARDrone' => [{ 'id' => 1, 'actions' => [1] }] } }

    expect { plan_loader.new(plan) }.to raise_error(ArgumentError, 'action 2 refers to unknown action 9')
  end
end
