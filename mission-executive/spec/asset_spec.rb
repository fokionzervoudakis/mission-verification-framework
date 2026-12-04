require_relative 'spec_helper'
require 'timeout'

require_relative '../mission'

RSpec.describe Asset do
  # Runs two assets of the given endurance with one action each, the second
  # action waiting on the first, and returns the actions.
  def run_pair(endurance, first, second)
    actions = [Action.new(1, first), Action.new(2, second)]
    actions.last.add_precondition(actions.first)
    type = Class.new(Asset) { self.endurance = endurance }
    assets = actions.map { |action| type.new(1).tap { |asset| asset.add_action(action) } }
    Timeout.timeout(5) { Mission.execute(assets) }
    actions
  end

  it 'spends no endurance before its first action can run' do
    expect(run_pair(2, 2, 2)).to all(be_completed)
  end

  it 'ends the mission when the remaining assets can never start' do
    expect(run_pair(1, 2, 1).map(&:completed?)).to eq([false, false])
  end

  it 'is not started by an idle sensor action' do
    type = Class.new(Asset) { self.endurance = 10 }
    actions = [TraversePathSegmentAction.new(1, 8), TraversePathSegmentAction.new(2, 5)]
    actions.last.add_precondition(actions.first)
    assets = actions.map { |action| type.new(1).tap { |asset| asset.add_action(action) } }
    assets.last.add_action(PhotoSurveillanceAction.new(3, 2))

    Mission.execute(assets)

    expect(actions).to all(be_completed)
  end

  it 'stops a sensor action when no kinetic action runs' do
    asset = Class.new(Asset) { self.endurance = 3 }.new(1)
    hover = HoverAction.new(1, 1)
    photo = PhotoSurveillanceAction.new(2, 2)
    [hover, photo].each { |action| asset.add_action(action) }

    Mission.execute([asset])

    expect(hover).to be_completed
    expect(photo).not_to be_completed
  end

  it 'ends the mission when an asset in flight has to wait' do
    type = Class.new(Asset) { self.endurance = 9 }
    actions = [Action.new(1, 1), Action.new(2, 1), Action.new(3, 2)]
    actions[1].add_precondition(actions[2])
    assets = [type.new(1), type.new(2)]
    actions.first(2).each { |action| assets.first.add_action(action) }
    assets.last.add_action(actions.last)

    Mission.execute(assets)

    expect(actions.map(&:completed?)).to eq([true, false, false])
  end

  it 'does not hide a wait behind an idle sensor action' do
    type = Class.new(Asset) { self.endurance = 20 }
    actions = [TraversePathSegmentAction.new(1, 8), TraversePathSegmentAction.new(2, 2),
               TraversePathSegmentAction.new(3, 2)]
    actions.last.add_precondition(actions.first)
    assets = [type.new(1), type.new(2)]
    assets.first.add_action(actions.first)
    [*actions.last(2), PhotoSurveillanceAction.new(4, 15)].each { |action| assets.last.add_action(action) }

    Mission.execute(assets)

    expect(actions.map(&:completed?)).to eq([false, true, false])
  end

  it 'does not end the mission with only a sensor action left' do
    type = Class.new(Asset) { self.endurance = 9 }
    actions = [TraversePathSegmentAction.new(1, 5), TraversePathSegmentAction.new(2, 1)]
    assets = actions.map { |action| type.new(1).tap { |asset| asset.add_action(action) } }
    assets.last.add_action(PhotoSurveillanceAction.new(3, 3))

    Mission.execute(assets)

    expect(actions).to all(be_completed)
  end
end
