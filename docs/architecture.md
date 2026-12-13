```mermaid
flowchart TD
    A("Plan (YAML)") --> B(Ontology + Prolog)
    B --> C("Classification (YAML)")
    A --> D("Templates (Ruby)")
    C --> D
    D --> E("PRISM model (.pm, .pctl)")
    E --> F(PRISM)
    F --> G(Results)

    classDef artifact fill:#f5efe0,stroke:#b59f6b,color:#4a3f1f
    classDef tool fill:#dcfce7,stroke:#22a55b,color:#14532d
    class A,C,E,G artifact
    class B,D,F tool
```
