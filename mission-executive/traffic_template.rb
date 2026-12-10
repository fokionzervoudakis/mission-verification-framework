#!/usr/bin/env ruby

require_relative 'asset_template'
require_relative 'template_util'
require_relative 'util'

class ClassLoader < OpLoader; defensive_copy :actions end

class HoverAction < KineticAction; attr_reader :concurrencies, :duration end

class LidarAction
  include ActionUtil

  attr_accessor :interval_calibration_factor, :section,
                :approaches_minimum_speed, :exceeds_minimum_speed, :exceeds_nominal_speed
  attr_reader :id, :interval
end

class TrafficLoader < ClassLoader
  def initialize(operation)
    super
    load(:actions, :interval_calibration_factor, :section,
         :approaches_minimum_speed, :exceeds_minimum_speed, :exceeds_nominal_speed)
  end
end

module TrafficTemplate
  def self.generate(actions)
    actions.grep(LidarAction).each do |lidar|
      hover = actions.find { |action| action.is_a?(HoverAction) && action.concurrencies.include?(lidar) }
      label = "[#{AssetTemplate.action_name hover}]"

      if lidar.section
        generate_lidar(lidar, hover, label)
        generate_section(lidar, label)
        puts "P=? [ F nse#{lidar.id} & spd#{lidar.section}=0 & !mod(d#{hover.id}, ci#{lidar.id})=0 ]"
      else
        generate_plain_lidar(lidar, hover, label)
      end
    end
  end

  # Listing 4.31: a lidar action that monitors a freeway section.
  def self.generate_lidar(action, hover, label)
    id = action.id
    reading = "mod(d#{hover.id}, ci#{id})=0 & r#{id}<#{hover.duration}"
    section = "spd#{action.section}=2"

    puts %(
const int i#{id} = #{action.interval};
const int icf#{id} = #{action.interval_calibration_factor};
formula ci#{id} = nse#{id} ? i#{id} * icf#{id} : i#{id};

module LidarAction#{id}
  r#{id} : [0..#{hover.duration}] init 0;
  nse#{id} : bool init false;
  #{label} #{reading} & #{section} -> (r#{id}'=r#{id}+1)&(nse#{id}'=true);
  #{label} #{reading} & !#{section} -> (r#{id}'=r#{id}+1)&(nse#{id}'=false);
  #{label} !mod(d#{hover.id}, ci#{id})=0 -> true;
endmodule
)
  end

  # Appendix F.98: a lidar action that monitors no freeway section, which no
  # template listing in the thesis covers.
  def self.generate_plain_lidar(action, hover, label)
    id = action.id

    puts %(
const int i#{id} = #{action.interval};

module LidarAction#{id}
  r#{id} : [0..#{hover.duration}] init 0;
  #{label} mod(d#{hover.id}, i#{id})=0 & r#{id}<#{hover.duration} -> (r#{id}'=r#{id}+1);
  #{label} !mod(d#{hover.id}, i#{id})=0 -> true;
endmodule
)
  end

  # Listing 4.31: the freeway section a lidar action monitors.
  def self.generate_section(action, label)
    id = action.section
    exceeds_minimum = action.exceeds_minimum_speed
    approaches_minimum = action.approaches_minimum_speed
    exceeds_nominal = action.exceeds_nominal_speed

    puts %(
module FreewaySection#{id}
  spd#{id} : [0..2] init 1;
  #{label} spd#{id}=0 -> #{complement exceeds_minimum}:(spd#{id}'=0) + #{exceeds_minimum}:(spd#{id}'=1);
  #{label} spd#{id}=1 -> #{approaches_minimum}:(spd#{id}'=0) + \
#{complement(exceeds_nominal, approaches_minimum)}:(spd#{id}'=1) + #{exceeds_nominal}:(spd#{id}'=2);
  #{label} spd#{id}=2 -> #{complement exceeds_nominal}:(spd#{id}'=1) + #{exceeds_nominal}:(spd#{id}'=2);
endmodule
)
  end
end

execute do |operation|
  puts('=' * 50)
  puts "traffic surveillance constructs for #{operation}..."
  puts('-' * 50)
  AssetTemplate.reset
  TrafficTemplate.generate(TrafficLoader.new(operation).actions)
end
