set quiet

BOLD := `printf "\033[1m"`
RED := `printf "\033[31m"`
RESET := `printf "\033[0m"`

[private]
default:
    just --list

# Install dependencies
[group('setup')]
install: githooks
    brew install ruby
    brew install swi-prolog
    brew install betterleaks
    bundle install

# Install Git hooks
[group('setup')]
[private]
githooks:
    git config core.hooksPath hooks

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
# Save the Prolog and PRISM output, then run the tests that read it
[group('dev')]
output: prolog-output prism-output test
