#!/usr/bin/env ruby

require_relative 'asset_template'
require_relative 'template_util'
require_relative 'util'

class KineticAction < Action; attr_reader :duration, :subjects end
class SensorAction < Action; attr_reader :id, :duration, :subjects end

module ActionTemplate
  def self.generate(action)
    id = action.id
    asset = action.asset.id
    guard = [*waits(action).map { |subject| "d#{subject.id}=0" }, "d#{id}>0", "e#{asset}>0"].join(' & ')

    step = AssetTemplate.action_name(action)
    commands = [*waiting_command(action, step), "[#{step}] #{guard} -> (d#{id}'=d#{id}-1);",
                *finished_command(action, step)]

    puts %(
const int max_d#{id} = #{action.duration};

module #{action.class}#{id}
  d#{id} : [0..max_d#{id}] init max_d#{id};
  #{commands.join("\n#{"\s" * 2}")}
endmodule
)
  end

  # A shared step must be able to run while the action waits for its own asset.
  # A leading subject runs on its own step, so it needs no such command.
  def self.waiting_command(action, step)
    return unless step.start_with?('asst')

    subjects = action.subjects.select { |subject| subject.asset == action.asset && subject.type != :leading_subject }
    "[#{step}] #{subjects.map { |subject| "d#{subject.id}>0" }.join(' | ')} -> true;" if subjects.any?
  end

  # A finished action must not block a shared step that its asset still uses:
  # a later action of the asset runs on it, or the asset idles on it.
  def self.finished_command(action, step)
    return unless step.start_with?('asst')

    later = action.asset.kinetic_actions.drop_while { |other| other != action }.drop(1)
    used = later.any? { |other| AssetTemplate.action_name(other) == step } ||
           AssetTemplate.last_action_name(action.asset.last) == step
    "[#{step}] d#{action.id}=0 -> true;" if used
  end

  # The asset's steps after its kinetic precondition, or all if it waits on a sensor action.
  def self.sensor_steps(action)
    kinetic = action.asset.kinetic_actions
    preconditions = action.subjects.select { |subject| kinetic.include?(subject) }
    unless preconditions.empty? || action.subjects.any?(&:is_sensor_action?)
      kinetic = kinetic.drop(preconditions.map { |subject| kinetic.index(subject) }.max + 1)
    end
    kinetic.map { |other| AssetTemplate.action_name(other) }.uniq
  end

  # A leading subject runs on its own step, so an action of another asset
  # waits for it through the shared step rather than a guard.
  def self.waits(action)
    action.subjects.reject { |subject| subject.type == :leading_subject && subject.asset != action.asset }
  end
end

if $PROGRAM_NAME == __FILE__
  execute do |operation|
    puts('=' * 50)
    puts "action modules for #{operation}..."
    puts('-' * 50)
    AssetTemplate.reset
    assets = ClassLoader.new(operation).assets
    assets.flat_map(&:kinetic_actions).each { |action| ActionTemplate.generate action }
    assets.flat_map(&:sensor_actions).each { |action| puts "\nconst int max_d#{action.id} = #{action.duration};" }
  end
end
