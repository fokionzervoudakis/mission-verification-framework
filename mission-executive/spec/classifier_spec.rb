require_relative 'spec_helper'
require 'active_support/inflector'
require 'yaml'

# Prolog must give every action the class it has in the classification file.
RSpec.describe 'classifications' do
  Dir["#{ROOT}/data/prolog-output/operation_*.txt"].each do |file|
    operation = File.basename(file, '.txt')

    it "classifies #{operation} as Prolog does" do
      # Keep the classes Prolog confirmed: "Success: hover_action_6 is a singleton subject"
      prolog = File.readlines(file, chomp: true).select { |line| line.start_with?('Success') }

      # Take the action and its class: ["hover_action_6", "singleton_subject"]
      prolog = prolog.map { |line| [line.split[1], line.split.drop(4).join('_')] }

      # Name each action in the classification file the same way: HoverAction 6 -> "hover_action_6"
      classification = YAML.load_file("#{ROOT}/mission-executive/classifications/#{operation}.yaml")
      classification['Action'].each do |type, actions|
        # Prolog does not classify photo and lidar actions.
        next unless %w[HoverAction TraversePathSegmentAction].include?(type)

        actions.each do |action|
          expect(prolog).to include(["#{type.underscore}_#{action['id']}", action['type']])
        end
      end
    end
  end
end
