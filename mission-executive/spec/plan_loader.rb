require_relative '../op_loader'

# Loads a plan given as a hash instead of a file.
class PlanLoader < OpLoader
  def read_file(file, dir = :operations)
    file.is_a?(Hash) ? file : super
  end
end
