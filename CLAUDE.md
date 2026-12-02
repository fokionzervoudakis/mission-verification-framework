# CLAUDE.md

A research project that verifies UAV mission plans. Each mission exists in several forms that must stay in step.

## Forms

| Form | Where |
| --- | --- |
| Plan | `mission-executive/operations/operation_*.yaml` |
| PRISM model | `models/operation_*/operation_*.pm` and `.pctl` |
| Prolog | `prolog-kb/operation_*.pl` (16 plans only) |
| Classification | `mission-executive/classifications/operation_*.yaml` |
| Executive | `mission-executive/mission.rb`, `asset.rb`, `action.rb` |
| Ontology | `ontology/*.owl` (domain classes and limits; missions 4a, 4b, 4c, 5a, 5b and A) |

## What must agree

- **Plan and model**: actions, owning asset, preconditions, durations, intervals, endurance, and "point of failure" comments.
- **Plan and Prolog**: ownership and preconditions of kinetic actions.
- **Classification and Prolog**: every class in a classification file is confirmed by the Prolog rules.
- **Classification and model**: the model's shared step is named after one of the primary assets (`asst1` is asset 1). A plan can have several primary assets; the model uses one.
- **Executive and model**: which actions are left unfinished.
- **Ontology and plan**: for the missions with an ontology file, the actions, owning asset, preconditions and lidar concurrency.
- **Ontology and the rest**: the endurance limit of each asset type (`asset_data.yaml` and the schema), vulnerability and risk threshold (classification and model), interval calibration factors and freeway speed probabilities (`operation_5b` model), and the classes behind the Prolog rules.
- **Repo and thesis** (`docs/thesis.pdf`): behaviour and PRISM results. `docs/thesis-alignment.md` records where the repo differs.

What is not a defect is listed at the end of this file.

## Rules

- No single form is the reference. When forms disagree, compare all of them, report which agree, and ask. Do not pick a side and edit.
- Where the executive runs a plan differently from its model, the executive is the side to change.
- Never change one form alone. Update the others in the same commit, comments included.
- After changing a model, rerun PRISM and say whether any result changed.
- Do not edit anything while auditing or answering a question.

## Tests are not enough

`just test` checks every agreement above except the thesis and the full definitions of the ontology classes. Check those by reading the files.

## Regenerate after a change

| File | Command |
| --- | --- |
| `data/model-results.csv` | `just verify` |
| `data/model-states/` | `just states` |
| `data/mission-metrics.csv` | `just parse` |
| `docs/model-comparison.md` | Edit by hand |

## Not defects

- `just generate` prints only parts of a model. Missing output is not a defect.
- The executive does not model threat areas or sensing.
- Token counts and ratios no longer match the thesis's Table 6.1.
- The thesis appendix is out of date where the repo is stricter: the schema's minimum duration and the `operation_2u` guard.
