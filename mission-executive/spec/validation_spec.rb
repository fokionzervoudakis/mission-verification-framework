require_relative 'spec_helper'
require 'yaml'

# The missions must be valid: Prolog finds nothing missing in the ontology output and the plan.
RSpec.describe 'validation' do
  # Turns the ontology output into Prolog facts.
  def ontology_facts(operation)
    facts = []
    name = nil

    File.readlines("#{ROOT}/data/ontology-output/#{operation}.txt", chomp: true).each do |line|
      # "  hasWaypoint: Waypoint1, Waypoint2" -> "hasWaypoint" and ["Waypoint1", "Waypoint2"]
      key, values = line.strip.split(': ')
      values = values.split(', ')

      # A line with no indent starts a new action or asset: "HoverAction3: Action, HoverAction"
      name = key unless line.start_with?(' ')

      case key
      when 'hasAction' then values.each { |value| facts.push("has_action('#{name}', '#{value}')") }
      when 'hasWaypoint' then values.each { |value| facts.push("has_waypoint('#{name}', '#{value}')") }
      when 'hasStartPoint' then values.each { |value| facts.push("has_start_point('#{name}', '#{value}')") }
      when 'hasEndpoint' then values.each { |value| facts.push("has_endpoint('#{name}', '#{value}')") }
      when 'isConcurrentWith' then values.each { |value| facts.push("is_concurrent_with('#{name}', '#{value}')") }
      end
    end

    facts
  end

  # Turns the mission plan into Prolog facts.
  def plan_facts(operation)
    facts = []
    plan = YAML.load_file("#{ROOT}/mission-executive/operations/#{operation}.yaml")
    endurances = YAML.load_file("#{ROOT}/mission-executive/operations/asset_data.yaml")

    plan['Action'].each do |type, actions|
      actions.each do |action|
        # A lidar action has an interval instead of a duration.
        if type == 'LidarAction'
          facts.push("has_interval_in_seconds('#{type}#{action['id']}', #{action['interval']})")
        else
          facts.push("has_duration_in_seconds('#{type}#{action['id']}', #{action['duration']})")
        end
      end
    end

    plan['Asset'].each do |type, assets|
      assets.each do |asset|
        facts.push("has_asset(#{operation}, '#{type}#{asset['id']}')")
        facts.push("has_endurance_in_seconds('#{type}#{asset['id']}', #{endurances[type]['endurance']})")
      end
    end

    facts
  end

  # Gives Prolog the facts, then checks that the rule does not find the element invalid.
  def valid?(facts, rule)
    add_facts = facts.map { |fact| "assertz(#{fact})" }.join(', ')
    rules = "#{ROOT}/prolog-kb/existential_quantification_rules.pl"

    system('swipl', '-q', '-g', "#{add_facts}, not(#{rule})", '-t', 'halt', rules)
  end

  it 'accepts operation_4a' do
    facts = ontology_facts('operation_4a') + plan_facts('operation_4a')

    expect(valid?(facts, 'invalid_mission(operation_4a)')).to be(true)
    expect(valid?(facts, "invalid_asset('Hummingbird1')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction1')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction2')")).to be(true)
    expect(valid?(facts, "invalid_hover_action('HoverAction3')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction4')")).to be(true)
  end

  it 'accepts operation_4b' do
    facts = ontology_facts('operation_4b') + plan_facts('operation_4b')

    expect(valid?(facts, 'invalid_mission(operation_4b)')).to be(true)
    expect(valid?(facts, "invalid_asset('Hummingbird1')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction1')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction2')")).to be(true)
    expect(valid?(facts, "invalid_hover_action('HoverAction3')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction4')")).to be(true)
  end

  it 'accepts operation_4c' do
    facts = ontology_facts('operation_4c') + plan_facts('operation_4c')

    expect(valid?(facts, 'invalid_mission(operation_4c)')).to be(true)
    expect(valid?(facts, "invalid_asset('Hummingbird1')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction1')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction2')")).to be(true)
    expect(valid?(facts, "invalid_hover_action('HoverAction3')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction4')")).to be(true)
    expect(valid?(facts, "invalid_photo_surveillance_action('PhotoSurveillanceAction5')")).to be(true)
  end

  it 'accepts operation_5a' do
    facts = ontology_facts('operation_5a') + plan_facts('operation_5a')

    expect(valid?(facts, 'invalid_mission(operation_5a)')).to be(true)
    expect(valid?(facts, "invalid_asset('Hummingbird1')")).to be(true)
    expect(valid?(facts, "invalid_hover_action('HoverAction1')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction2')")).to be(true)
    expect(valid?(facts, "invalid_hover_action('HoverAction3')")).to be(true)
    expect(valid?(facts, "invalid_lidar_action('LidarAction4')")).to be(true)
    expect(valid?(facts, "invalid_lidar_action('LidarAction5')")).to be(true)
  end

  it 'accepts operation_5b' do
    facts = ontology_facts('operation_5b') + plan_facts('operation_5b')

    expect(valid?(facts, 'invalid_mission(operation_5b)')).to be(true)
    expect(valid?(facts, "invalid_asset('Hummingbird1')")).to be(true)
    expect(valid?(facts, "invalid_hover_action('HoverAction1')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction2')")).to be(true)
    expect(valid?(facts, "invalid_hover_action('HoverAction3')")).to be(true)
    expect(valid?(facts, "invalid_lidar_action('LidarAction4')")).to be(true)
    expect(valid?(facts, "invalid_lidar_action('LidarAction5')")).to be(true)
  end

  it 'accepts operation_A' do
    facts = ontology_facts('operation_A') + plan_facts('operation_A')

    expect(valid?(facts, 'invalid_mission(operation_A)')).to be(true)
    expect(valid?(facts, "invalid_asset('Hummingbird1')")).to be(true)
    expect(valid?(facts, "invalid_asset('Hummingbird2')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction1')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction2')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction3')")).to be(true)
    expect(valid?(facts, "invalid_traverse_path_segmentAction('TraversePathSegmentAction4')")).to be(true)
    expect(valid?(facts, "invalid_photo_surveillance_action('PhotoSurveillanceAction5')")).to be(true)
  end
end
