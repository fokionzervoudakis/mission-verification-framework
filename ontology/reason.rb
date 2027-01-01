# Prints what Openllet works out about a mission. Run by JRuby: see just output.
require 'java'

java_import 'openllet.owlapi.OpenlletReasonerFactory'
java_import 'org.semanticweb.owlapi.apibinding.OWLManager'
java_import 'org.semanticweb.owlapi.model.IRI'
java_import 'org.semanticweb.owlapi.model.parameters.Imports'
java_import 'org.semanticweb.owlapi.util.SimpleIRIMapper'

def names(entities)
  entities.map { |entity| entity.getIRI.to_s.split('#').last }.sort
end

# Read the ontologies that a mission imports from this folder, not the web.
manager = OWLManager.createOWLOntologyManager
Dir["#{__dir__}/*.owl"].each do |file|
  iri = File.read(file)[/ontologyIRI="(.+)"/, 1]
  manager.getIRIMappers.add(SimpleIRIMapper.new(IRI.create(iri), IRI.create(java.io.File.new(file))))
end

ontology = manager.loadOntologyFromOntologyDocument(java.io.File.new("#{__dir__}/#{ARGV.fetch(0)}.owl"))
reasoner = OpenlletReasonerFactory.getInstance.createReasoner(ontology)
abort "#{ARGV.fetch(0)} is inconsistent" unless reasoner.isConsistent

# Print the classes of each individual, then its links to other individuals.
ontology.getIndividualsInSignature(Imports::INCLUDED).sort_by { |individual| names([individual]) }.each do |individual|
  puts "#{names([individual]).first}: #{names(reasoner.getTypes(individual, false).getFlattened).join(', ')}"

  ontology.getObjectPropertiesInSignature(Imports::INCLUDED).sort_by { |property| names([property]) }.each do |property|
    values = names(reasoner.getObjectPropertyValues(individual, property).getFlattened)
    puts "  #{names([property]).first}: #{values.join(', ')}" if values.any?
  end
end
