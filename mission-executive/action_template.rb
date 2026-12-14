#!/usr/bin/env ruby

require_relative 'asset_template'
require_relative 'template_util'
require_relative 'util'

class KineticAction < Action; attr_reader :duration, :subjects end

module ActionTemplate
  def self.generate(action)
    id = action.id
    asset = action.asset.id
    guard = [*waits(action).map { |subject| "d#{subject.id}=0" }, "d#{id}>0", "e#{asset}>0"].join(' & ')

    puts %(
module #{action.class}#{id}
  d#{id} : [0..#{action.duration}] init #{action.duration};
  [#{AssetTemplate.action_name action}] #{guard} -> (d#{id}'=d#{id}-1);
endmodule
)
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
    ClassLoader.new(operation).assets.flat_map(&:kinetic_actions).each { |action| ActionTemplate.generate action }
  end
end
