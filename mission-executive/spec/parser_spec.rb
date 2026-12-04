require_relative 'spec_helper'
require 'stringio'
require 'tmpdir'

require_relative '../../parser/parser'

RSpec.describe 'parser' do
  # The line the parser prints for source saved as plan.<extension>.
  def count(extension, source)
    Dir.mktmpdir do |dir|
      File.write("#{dir}/plan.#{extension}", source)
      $stdout = StringIO.new
      # count_tokens reads token tables held by the top-level object
      TOPLEVEL_BINDING.receiver.send(:count_tokens, "#{dir}/plan.", extension)
      $stdout.string
    ensure
      $stdout = STDOUT
    end
  end

  it 'leaves comments out of yaml tokens' do
    plan = <<~YAML
      Action:
        HoverAction:
          - id: 1
            duration: 40 # point of failure
            preconditions: [2, 3]
    YAML

    expect(count(:yaml, plan)).to eq("plan.yaml,loc=5,tokens=18\n")
  end

  it 'counts the coordinates key as a yaml token' do
    without = count(:yaml, "- id: 1\n")
    with = count(:yaml, "- id: 1\n  coordinates: [-112.13, 36.08]\n")

    # the key, the colon, two brackets, the comma, the minus sign and two numbers
    expect(with[/tokens=(\d+)/, 1].to_i - without[/tokens=(\d+)/, 1].to_i).to eq(8)
  end

  it 'counts pctl tokens' do
    expect(count(:pctl, "P=? [ F d1=0 & d2=0 ]\n")).to eq("plan.pctl,loc=1,tokens=13\n")
  end

  it 'leaves comments out of dtmc tokens' do
    model = <<~PRISM
      dtmc

      const int e1 = 120; // endurance

      module asset1
        d1 : [0..40] init 40;
        [asst1] d1>0 -> (d1'=d1-1);
      endmodule
    PRISM

    expect(count(:pm, model)).to eq("plan.pm,loc=8,tokens=35\n")
  end
end
