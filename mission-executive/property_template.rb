#!/usr/bin/env ruby

require_relative 'template_util'
require_relative 'util'

class ClassLoader < OpLoader; defensive_copy :actions, :preconditions end

class Asset; attr_accessor :raf, :vulnerability end

class PropertyLoader < ClassLoader
  def initialize(operation)
    super
    load(:assets, :raf, :vulnerability)
  end
end

class LidarAction; include ActionUtil end
class SensorAction < Action; attr_reader :id end

module PropertyTemplate
  def self.generate(actions, assets, preconditions)
    # A photo action nothing waits for must finish too, unless the threat
    # conjuncts of a vulnerable asset stand for the sensing.
    sensing = assets.all? { |asset| asset.vulnerability.nil? }
    waited_for = preconditions.flatten.map(&:to_s)
    properties = ''
    actions.each do |action|
      prefix = properties.empty? ? 'd' : ' & d'
      property = get_property(action) || (action.id if sensing && terminal_sensor?(action, waited_for))
      properties += "#{prefix}#{property}=0" unless property.nil?
    end
    assets.each do |asset|
      properties += " & !a#{asset.id}d & raf#{asset.id}>#{asset.raf}" unless asset.vulnerability.nil?
    end
    puts "P=? [ F #{properties} ]"
  end

  def self.get_property(action)
    return unless action.is_kinetic_action?

    case action.type
    when :default_singleton,
            :default_terminal,
            :terminal_observer,
            :terminal_constrained_observer,
            :terminal_subject_constraint
      action.id
    end
  end

  def self.terminal_sensor?(action, waited_for)
    action.is_sensor_action? && !waited_for.include?(action.id)
  end
end

execute do |operation|
  puts "properties for #{operation}..."
  loader = PropertyLoader.new(operation)
  PropertyTemplate.generate(loader.actions, loader.assets, loader.preconditions)
end
