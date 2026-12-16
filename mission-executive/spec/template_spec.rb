require_relative 'spec_helper'
require 'open3'
require_relative 'prism_source'

RSpec.describe 'templates' do
  include PrismSource

  # Operations whose assets carry a vulnerability, and so get survivability constructs.
  vulnerable = %w[operation_4b operation_4c operation_4d operation_4e operation_4f operation_A]

  # Operations with lidar actions, and so traffic surveillance constructs. Only
  # lidar actions that monitor a freeway section (operation_5b) get properties.
  traffic = %w[operation_5a operation_5b]

  # The templates that print constructs for an operation.
  templates = lambda do |operation|
    names = %w[asset action property]
    names.push('survivability') if vulnerable.include?(operation)
    names.push('traffic') if traffic.include?(operation)
    names.map { |name| "#{ROOT}/mission-executive/#{name}_template.rb" }
  end

  def model_conjuncts(operation)
    conjuncts(File.read(Dir["#{ROOT}/models/*/#{operation}.pctl"].fetch(0)))
  end

  # Each template runs once per operation; the tests share its output.
  outputs = {}

  define_method(:generate) do |template, operation|
    outputs[[template, operation]] ||= begin
      generated, status = Open3.capture2(template, operation)
      expect(status).to be_success

      generated
    end
  end

  # The lines of PRISM source, without comments, alignment, properties, the
  # headings the templates print or parentheses around a lone variable.
  def constructs(source)
    lines = source.lines.map { |line| line.sub(%r{//.*}, '').gsub(/\((\w+)\)/, '\\1').squeeze(' ').strip }
    lines.grep_v(/\A(P=\?|[=-]+\z|.* for operation_\w+\.\.\.\z|\z)/)
  end

  # The conjuncts of the "P=? [ F a & b ]" properties in PRISM source.
  def conjuncts(source)
    source.scan(/^P=\? \[ F (.*) \]$/).flatten.flat_map { |property| property.split(' & ') }
  end

  # The module names of each operation's kinetic actions, read from its plan.
  kinetic_modules = {}

  define_method(:kinetic_modules) do |operation|
    kinetic_modules[operation] ||= begin
      script = <<~RUBY
        require '#{ROOT}/mission-executive/action_template'
        ClassLoader.new(ARGV[0]).assets.flat_map(&:kinetic_actions).each { |action| puts "\#{action.class}\#{action.id}" }
      RUBY
      names, status = Open3.capture2('ruby', '-e', script, operation)
      expect(status).to be_success

      names.split
    end
  end

  # The commands of each kinetic action module that match a pattern, by module.
  def kinetic_commands(source, operation, pattern)
    kinetic_modules(operation).to_h do |name|
      body = source[/^module #{name}$(.*?)^endmodule/m, 1]
      [name, body && constructs(body).grep(pattern)]
    end
  end

  # The commands that let a kinetic action wait, by module.
  def waiting_commands(source, operation)
    kinetic_commands(source, operation, /\A\[\w+\] d\d+>0( \| d\d+>0)* -> true;\z/)
  end

  # The commands that let a finished kinetic action take part in a step, by module.
  def finished_commands(source, operation)
    kinetic_commands(source, operation, /\A\[\w+\] d\d+=0 -> true;\z/)
  end

  Dir["#{ROOT}/mission-executive/operations/operation_*.yaml"].each do |file|
    operation = File.basename(file, '.yaml')

    it "#{operation} model property is generated" do
      generated = templates[operation].flat_map { |template| conjuncts(generate(template, operation)) }

      expect(model_conjuncts(operation) - generated).to be_empty
    end

    it "#{operation} model properties are generated whole" do
      model = File.read(Dir["#{ROOT}/models/*/#{operation}.pctl"].fetch(0)).scan(/^P=\?.*$/)
      generated = templates[operation].flat_map { |template| generate(template, operation).scan(/^P=\?.*$/) }

      expect(generated).to match_array(model)
    end

    it "#{operation} model type is generated" do
      model = constructs(File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0))).first
      generated = constructs(generate("#{ROOT}/mission-executive/asset_template.rb", operation)).first

      expect(generated).to eq(model)
    end

    it "#{operation} duration constants are generated" do
      model = constructs(File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0))).grep(/\Aconst int max_d\d+ /)
      generated = constructs(generate("#{ROOT}/mission-executive/action_template.rb", operation))

      expect(model - generated).to be_empty
    end

    it "#{operation} waiting commands are generated" do
      model = expand(File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0)))
      generated = generate("#{ROOT}/mission-executive/action_template.rb", operation)

      expect(waiting_commands(generated, operation)).to eq(waiting_commands(model, operation))
    end

    it "#{operation} finished commands are generated" do
      model = expand(File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0)))
      generated = generate("#{ROOT}/mission-executive/action_template.rb", operation)

      expect(finished_commands(generated, operation)).to eq(finished_commands(model, operation))
    end

    it "#{operation} sensor steps are generated" do
      model = expand(File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0)))
      steps = ->(name) { model[/^module #{name}$(.*?)^endmodule/m, 1].scan(/^\s*\[(\w+)\]/).flatten.uniq.sort }
      script = <<~RUBY
        require '#{ROOT}/mission-executive/action_template'
        AssetTemplate.reset
        ClassLoader.new(ARGV[0]).assets.flat_map(&:sensor_actions).each do |action|
          puts ["\#{action.class}\#{action.id}", *ActionTemplate.sensor_steps(action).sort].join(' ')
        end
      RUBY
      generated, status = Open3.capture2('ruby', '-e', script, operation)
      expect(status).to be_success

      generated.lines.map(&:split).each { |name, *generated_steps| expect(generated_steps).to eq(steps[name]) }
    end

    it "#{operation} model has every line the templates print" do
      model = constructs(expand(File.read(Dir["#{ROOT}/models/*/#{operation}.pm"].fetch(0))))

      templates[operation].each do |template|
        generated = generate(template, operation)
        expect(constructs(generated) + conjuncts(generated)).not_to be_empty

        expect(constructs(generated) - model).to be_empty
        expect(conjuncts(generated) - model_conjuncts(operation)).to be_empty
      end
    end
  end
end
