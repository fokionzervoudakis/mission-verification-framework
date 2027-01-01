set quiet

BOLD := `printf "\033[1m"`
RED := `printf "\033[31m"`
RESET := `printf "\033[0m"`

# brew's openjdk is keg-only, so brew leaves it off PATH.
export PATH := `brew --prefix openjdk` / "bin:" + env("PATH")

[private]
default:
    just --list

# Install dependencies
[group('setup')]
install: githooks jars
    brew install ruby
    brew install swi-prolog
    brew install java
    brew install betterleaks
    bundle install

# Install Git hooks
[group('setup')]
[private]
githooks:
    git config core.hooksPath hooks

# Download JRuby and the Openllet reasoner
[group('setup')]
[private]
jars:
    rm -rf lib/
    mkdir lib
    cd lib/ && curl --fail --fail-early --remote-name-all \
        "https://repo1.maven.org/maven2/com/github/ben-manes/caffeine/caffeine/2.6.1/caffeine-2.6.1.jar" \
        "https://repo1.maven.org/maven2/com/github/galigator/openllet/openllet-core/2.6.5/openllet-core-2.6.5.jar" \
        "https://repo1.maven.org/maven2/com/github/galigator/openllet/openllet-functions/2.6.5/openllet-functions-2.6.5.jar" \
        "https://repo1.maven.org/maven2/com/github/galigator/openllet/openllet-owlapi/2.6.5/openllet-owlapi-2.6.5.jar" \
        "https://repo1.maven.org/maven2/com/github/vsonnier/hppcrt/0.7.5/hppcrt-0.7.5.jar" \
        "https://repo1.maven.org/maven2/com/google/guava/guava/27.1-jre/guava-27.1-jre.jar" \
        "https://repo1.maven.org/maven2/commons-io/commons-io/2.6/commons-io-2.6.jar" \
        "https://repo1.maven.org/maven2/javax/inject/javax.inject/1/javax.inject-1.jar" \
        "https://repo1.maven.org/maven2/javax/xml/bind/jaxb-api/2.3.0/jaxb-api-2.3.0.jar" \
        "https://repo1.maven.org/maven2/net/sourceforge/owlapi/owlapi-distribution/5.1.9/owlapi-distribution-5.1.9.jar" \
        "https://repo1.maven.org/maven2/org/apache/commons/commons-rdf-api/0.5.0/commons-rdf-api-0.5.0.jar" \
        "https://repo1.maven.org/maven2/org/eclipse/rdf4j/rdf4j-model/2.3.2/rdf4j-model-2.3.2.jar" \
        "https://repo1.maven.org/maven2/org/eclipse/rdf4j/rdf4j-rio-api/2.3.2/rdf4j-rio-api-2.3.2.jar" \
        "https://repo1.maven.org/maven2/org/eclipse/rdf4j/rdf4j-util/2.3.2/rdf4j-util-2.3.2.jar" \
        "https://repo1.maven.org/maven2/org/jgrapht/jgrapht-core/1.1.0/jgrapht-core-1.1.0.jar" \
        "https://repo1.maven.org/maven2/org/jruby/jruby-complete/10.1.3.1/jruby-complete-10.1.3.1.jar" \
        "https://repo1.maven.org/maven2/org/slf4j/slf4j-api/1.7.25/slf4j-api-1.7.25.jar" \
        "https://repo1.maven.org/maven2/org/slf4j/slf4j-nop/1.7.25/slf4j-nop-1.7.25.jar" \
        "https://repo1.maven.org/maven2/org/tukaani/xz/1.6/xz-1.6.jar"

# Update dependencies
[group('setup')]
update:
    echo "{{RED}}{{BOLD}}Updating dependencies...{{RESET}}"
    bundle update

# Generate PRISM DTMC/PCTL code from templates
[group('dev')]
generate:
    echo "{{RED}}{{BOLD}}Generating PRISM code from templates...{{RESET}}"
    cd mission-executive/ && \
        ./asset_template.rb && \
        ./action_template.rb && \
        ./survivability_template.rb && \
        ./traffic_template.rb && \
        ./property_template.rb

# Run tests
[group('dev')]
test:
    echo "{{RED}}{{BOLD}}Running tests...{{RESET}}"
    bundle exec rspec mission-executive/spec
    swipl --on-error=status -q -g run_tests -t halt prolog-kb/classification_test.pl
    swipl --on-error=status -q -g run_tests -t halt prolog-kb/validation_test.pl

# Lint sources
[group('dev')]
lint:
    echo "{{RED}}{{BOLD}}Linting sources...{{RESET}}"
    bundle exec rubocop

# Validate, execute, generate, classify and parse
[group('dev')]
run: validate execute generate classify parse

# kwalify exits 0 for a plan that breaks the schema
# Validate mission plans
[group('dev')]
validate plan="mission-executive/operations/operation_*":
    echo "{{RED}}{{BOLD}}Validating mission plans...{{RESET}}"
    output=$(bundle exec kwalify -lf mission-executive/operations/schema.yaml {{plan}}) && \
        printf "%s\n" "$output" && \
        ! printf "%s\n" "$output" | grep -q INVALID

# Execute individual mission plans
[group('dev')]
execute:
    echo "{{RED}}{{BOLD}}Executing mission plans...{{RESET}}"
    cd mission-executive/ && ./mission.rb

# Use SWI-Prolog to classify UAV mission elements
[group('dev')]
classify:
    echo "{{RED}}{{BOLD}}Classifying mission elements...{{RESET}}"
    cd prolog-kb/ && \
        find . -name 'operation_*' | sort | xargs -I {} swipl --on-error=status -q -s {} -t halt

# Execute the parser
[group('dev')]
parse:
    echo "{{RED}}{{BOLD}}Parsing plans and models...{{RESET}}"
    cd parser/ && ./parser.rb && ./metrics.rb

# Save what the reasoner works out about each mission that has an ontology
[private]
ontology-output:
    echo "{{RED}}{{BOLD}}Saving the ontology output...{{RESET}}"
    mkdir -p data/ontology-output
    for plan in mission-executive/operations/operation_*.yaml; do \
        name=$(basename $plan .yaml); \
        [ -f ontology/$name.owl ] || continue; \
        java --enable-native-access=ALL-UNNAMED --sun-misc-unsafe-memory-access=allow \
            -cp "lib/*" \
            org.jruby.Main ontology/reason.rb $name > data/ontology-output/$name.txt || exit 1; \
    done

# Save the Prolog output without its colours
[private]
prolog-output:
    echo "{{RED}}{{BOLD}}Saving the Prolog output...{{RESET}}"
    mkdir -p data/prolog-output
    cd prolog-kb/ && for file in operation_*.pl; do \
        output=../data/prolog-output/$(basename $file .pl).txt; \
        swipl --on-error=status -q -s $file -t halt > $output || exit 1; \
        sed -i '' "s/$(printf '\033')\[[0-9]*m//g" $output; \
    done

# Save the states, transitions, labels and results of the PRISM models
[private]
prism-output:
    echo "{{RED}}{{BOLD}}Saving the PRISM output...{{RESET}}"
    mkdir -p data/prism-output
    for model in models/*/*.pm; do \
        name=$(basename $model .pm); \
        ~/prism/bin/prism $model ${model%.pm}.pctl \
            -exportstates data/prism-output/$name.sta \
            -exporttrans data/prism-output/$name.tra \
            -exportlabels data/prism-output/$name.lab \
            -exportresults data/prism-output/$name.txt > /dev/null || exit 1; \
    done

# PRISM must be installed in ~/prism
# Save the ontology, Prolog and PRISM output, then run the tests that read it
[group('dev')]
output: ontology-output prolog-output prism-output test
