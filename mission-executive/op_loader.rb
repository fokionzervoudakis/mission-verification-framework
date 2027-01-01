# kwalify needs the gem versions in the Gemfile.
ENV['BUNDLE_GEMFILE'] ||= "#{__dir__}/../Gemfile"
require 'bundler/setup'
require 'kwalify'
require 'yaml'

require_relative 'core'
require_relative 'action'
require_relative 'asset'
require_relative 'lidar_action'

class OpLoader
  def self.loader(*method_names)
    method_names.each do |name|
      define_method("load_#{name}") do
        instance_variable_get("@#{name}").each_pair do |observer_id, subject_ids|
          subject_ids.each do |subject_id|
            unless @actions.key?(subject_id)
              raise ArgumentError, "action #{observer_id} refers to unknown action #{subject_id}"
            end

            case name
            when :concurrencies then id1 = subject_id
                                     id2 = observer_id
            when :preconditions then id1 = observer_id
                                     id2 = subject_id
            end
            # A lidar action never completes, so nothing waiting on it would ever run.
            if name == :preconditions && !@actions.fetch(id2).is_a?(Action)
              raise ArgumentError, "action #{id2} cannot be a precondition"
            end

            action = @actions.fetch(id1)
            raise ArgumentError, "action #{id1} takes no #{name}" unless action.respond_to?("add_#{name.singularize}")

            action.send("add_#{name.singularize}", @actions.fetch(id2))
          end
        end
      end
    end
  end

  defensive_copy :assets
  loader :concurrencies, :preconditions

  def initialize(operation)
    plan = read_file(operation)
    validate(plan)
    @op_file = plan.symbolize_keys!
    @actions = {}
    @concurrencies = {}
    @preconditions = {}
    @assets = {}
    %i[actions concurrencies preconditions assets].each { |collection| send("load_#{collection}") }
  end

  # Ids of the actions left unfinished.
  def unfinished
    @actions.select { |_id, action| action.is_a?(Action) && !action.completed? }.keys
  end

  # The endurance of each asset and the duration of each action left, under
  # the names the models use, such as { "e1" => 0, "d1" => 0, "d2" => 1 }.
  def time_left
    actions = @actions.select { |_id, action| action.is_a?(Action) }
    @assets.to_h { |id, asset| ["e#{id}", asset.endurance] }
           .merge(actions.to_h { |id, action| ["d#{id}", action.duration] })
  end

  private

  def read_file(file, dir = :operations)
    YAML.safe_load_file("#{__dir__}/#{dir}/#{file}.yaml")
  end

  def load_file(file, dir = :operations)
    read_file(file, dir).symbolize_keys!
  end

  # Rejects a plan that breaks the schema.
  def validate(plan)
    errors = Kwalify::Validator.new(read_file(:schema)).validate(plan)
    raise ArgumentError, errors.join(', ') if errors.any?
  end

  def load_actions
    @op_file.fetch(:Action).each_pair do |type, actions|
      actions.symbolize_keys!.each do |action|
        id = action.fetch(:id)
        raise ArgumentError, "duplicate action id: #{id}" if @actions.key?(id)

        @actions[id] = type.to_c.new(id, type == :LidarAction ? action.fetch(:interval) : action.fetch(:duration))
        @concurrencies[id] = action.fetch(:concurrencies) if action.include?(:concurrencies)
        @preconditions[id] = action.fetch(:preconditions) if action.include?(:preconditions)
      end
    end
  end

  # The endurance an asset of each type has unless its plan says otherwise.
  def load_endurances
    load_file(:asset_data).each_pair { |type, asset| type.to_c.endurance = asset.fetch(:endurance) }
  end

  def load_assets
    load_endurances
    @owners = {}
    @op_file.fetch(:Asset).each_pair do |type, assets|
      assets.symbolize_keys!.each do |asset|
        id = asset.fetch(:id)
        raise ArgumentError, "duplicate asset id: #{id}" if @assets.key?(id)

        @assets[id] = type.to_c.new(id, asset[:endurance])
        asset.fetch(:actions).each { |action| assign(action, id) }
      end
    end
    unowned, = @actions.find { |id, action| action.is_a?(Action) && !@owners.key?(id) }
    raise ArgumentError, "action #{unowned} belongs to no asset" if unowned
  end

  def assign(action, asset)
    raise ArgumentError, "asset #{asset} refers to unknown action #{action}" unless @actions.key?(action)

    # A lidar action runs only through the hover action it is concurrent with.
    raise ArgumentError, "asset #{asset} cannot own action #{action}" unless @actions.fetch(action).is_a?(Action)
    raise ArgumentError, "action #{action} belongs to assets #{@owners[action]} and #{asset}" if @owners.key?(action)

    @owners[action] = asset
    @assets[asset].add_action(@actions.fetch(action))
  end
end
