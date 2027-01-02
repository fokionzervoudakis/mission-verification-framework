require_relative 'spec_helper'
require_relative 'plan_loader'
require_relative '../mission'
require 'timeout'

# The assets must wait and fly correctly: also in cases that no mission covers.
RSpec.describe 'assets' do
  # Runs a plan, and stops if it never ends.
  def run(plan)
    loader = PlanLoader.new(plan)
    Timeout.timeout(5) { Mission.execute(loader.assets) }
    loader
  end

  it 'does not start an asset for a photo action' do
    plan = { 'Action' => { 'TraversePathSegmentAction' => [{ 'id' => 1, 'duration' => 8 },
                                                           { 'id' => 2, 'duration' => 5, 'preconditions' => [1] }],
                           'PhotoSurveillanceAction' => [{ 'id' => 3, 'duration' => 2 }] },
             'Asset' => { 'Hummingbird' => [{ 'id' => 1, 'endurance' => 10, 'actions' => [1] },
                                            { 'id' => 2, 'endurance' => 10, 'actions' => [2, 3] }] } }

    # Asset 2 waits for 8 steps and then flies for 5.
    expect(run(plan).time_left).to include('e2' => 5, 'd2' => 0)
  end

  it 'does not run a photo action before its asset starts' do
    plan = { 'Action' => { 'TraversePathSegmentAction' => [{ 'id' => 1, 'duration' => 8 },
                                                           { 'id' => 2, 'duration' => 1, 'preconditions' => [1] }],
                           'PhotoSurveillanceAction' => [{ 'id' => 3, 'duration' => 5 }] },
             'Asset' => { 'Hummingbird' => [{ 'id' => 1, 'actions' => [1] },
                                            { 'id' => 2, 'actions' => [2, 3] }] } }

    # Asset 2 flies for 1 step, so the photo action has 4 of its 5 left.
    expect(run(plan).time_left).to include('d2' => 0, 'd3' => 4)
  end

  it 'ends the mission when an asset has to wait, even with a photo action left' do
    plan = { 'Action' => { 'TraversePathSegmentAction' => [{ 'id' => 1, 'duration' => 8 },
                                                           { 'id' => 2, 'duration' => 2 },
                                                           { 'id' => 3, 'duration' => 2, 'preconditions' => [1] }],
                           'PhotoSurveillanceAction' => [{ 'id' => 4, 'duration' => 15 }] },
             'Asset' => { 'Hummingbird' => [{ 'id' => 1, 'actions' => [1] },
                                            { 'id' => 2, 'actions' => [2, 3, 4] }] } }

    expect(run(plan).unfinished).to eq([1, 3, 4])
  end

  it 'ends the mission when the assets left can never start' do
    plan = { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 2 },
                                             { 'id' => 2, 'duration' => 1, 'preconditions' => [1] }] },
             'Asset' => { 'Hummingbird' => [{ 'id' => 1, 'endurance' => 1, 'actions' => [1] },
                                            { 'id' => 2, 'actions' => [2] }] } }

    expect(run(plan).unfinished).to eq([1, 2])
  end
end
