require_relative 'spec_helper'
require_relative 'prism_source'
require_relative '../asset_template'

# Loads a plan and its classification given as hashes instead of files.
class ClassifiedPlanLoader < ClassLoader
  def read_file(file, dir = :operations)
    file.is_a?(Hash) ? file.fetch(dir) : super
  end
end

# The generator must print the right code: the same as the models and their properties.
RSpec.describe 'templates' do
  include PrismSource

  # Run each template once for all missions, and sort its lines by mission.
  before(:all) do
    @generated = Hash.new('')

    Dir["#{ROOT}/mission-executive/*_template.rb"].each do |template|
      operation = nil

      `#{template}`.lines.each do |line|
        # A heading names the mission: "asset modules for operation_1a..." -> "operation_1a"
        operation = line.split.last.delete('.') if line.end_with?("...\n")
        @generated[operation] += line
      end
    end
  end

  # The sorted lines of code, without comments, spaces and the headings
  # the templates print.
  def code(source)
    lines = source.lines.map { |line| line.strip.split('//').first.to_s.delete(' ') }
    lines.reject { |line| line.empty? || line.start_with?('==', '--') || line.end_with?('...') }.sort
  end

  Dir["#{ROOT}/models/*/*.pm"].each do |file|
    operation = File.basename(file, '.pm')

    it "generates #{operation}" do
      model = File.read(file)
      properties = File.read(file.sub('.pm', '.pctl'))

      expect(code(@generated[operation])).to eq(code("#{expand(model)}\n#{properties}"))
    end
  end

  # A plan whose primary asset has the given id.
  def plan(primary, other)
    { operations: { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'duration' => 5 },
                                                    { 'id' => 2, 'duration' => 5, 'preconditions' => [1, 3] },
                                                    { 'id' => 3, 'duration' => 5 }] },
                    'Asset' => { 'ARDrone' => [{ 'id' => primary, 'actions' => [1, 2] },
                                               { 'id' => other, 'actions' => [3] }] } },
      classifications: { 'Action' => { 'HoverAction' => [{ 'id' => 1, 'type' => 'observer_precondition' },
                                                         { 'id' => 2, 'type' => 'terminal_observer' },
                                                         { 'id' => 3, 'type' => 'singleton_subject' }] },
                         'Asset' => { 'ARDrone' => [{ 'id' => primary, 'type' => 'primary_asset' }] } } }
  end

  def generate(plan)
    AssetTemplate.load_plan(ClassifiedPlanLoader, plan).assets.each { |asset| AssetTemplate.generate(asset) }
  end

  it 'chooses the primary asset of each plan' do
    expect { generate(plan(1, 2)) }.to output(/\[asst1\]/).to_stdout
    expect { generate(plan(2, 1)) }.to output(/\[asst2\]/).to_stdout
  end
end
