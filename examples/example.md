---
title: printmaid example
author: printmaid
date: 2026-12-08
---

# Introduction

This document shows the diagram types printmaid renders. Regular
Markdown, *emphasis*, `code` and tables work as usual:

| Tool     | Renders        |
|----------|----------------|
| mmdc     | Mermaid        |
| plantuml | PlantUML       |
| pandoc   | everything else |

# Mermaid

A plain block:

```mermaid
flowchart LR
    md[Markdown] --> pandoc{pandoc}
    pandoc -->|Lua filter| diagrams[Diagrams]
    diagrams --> pdf[(PDF)]
    pandoc --> pdf
```

With a caption, an id and a width:

```{.mermaid #fig-sequence caption="Rendering a **Mermaid** block" width=70%}
sequenceDiagram
    participant U as User
    participant P as printmaid
    participant M as mmdc
    U->>P: printmaid doc.md
    P->>M: diagram source
    M-->>P: PDF image
    P-->>U: doc.pdf
```

# PlantUML

`@startuml` and `@enduml` are optional:

```plantuml
class Document {
  +title: String
  +render(): PDF
}
class Diagram
Document "1" *-- "*" Diagram
```

```{.puml caption="An activity diagram"}
@startuml
start
:Read Markdown;
if (diagram block?) then (yes)
  :Render image;
else (no)
  :Keep as text;
endif
:Write PDF;
stop
@enduml
```

# Code stays code

Blocks in other languages are left alone:

```bash
printmaid examples/example.md --open
```
