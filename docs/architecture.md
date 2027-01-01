# Architecture

## The pipeline

```mermaid
flowchart TD
    A(Mission plan<br/>mission-executive/operations) ==>|just classify| B(Classification<br/>mission-executive/classifications)
    A ==>|just generate| C(PRISM model<br/>models)
    B ==>|just generate| C
    C ==>|just output| D(Results<br/>data/prism-output)
    D ==>|"just execute, if acceptable"| E(Mission executive<br/>mission-executive/mission.rb)
    A ==>|just parse| F(Metrics<br/>data/mission-metrics.csv)
    C ==>|just parse| F

    S(Schema<br/>mission-executive/operations/schema.yaml) -->|just validate| A
    O(Ontology) --> B
    P(Prolog rules<br/>prolog-kb) --> B
    T(Templates<br/>mission-executive/*_template.rb) --> C

    classDef artifact fill:#f5efe0,stroke:#b59f6b,color:#4a3f1f
    classDef input fill:#dbeafe,stroke:#3b82f6,color:#1e3a8a
    class A,B,C,D,E,F artifact
    class S,O,P,T input
```
