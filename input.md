# Agentic Invoice Audit Architecture

Assignment by David Whiting (email: david.g.whiting@gmail.com)


## 1. Executive Summary

This proposal presents an architectural blueprint for agent-first invoice auditing under enterprise constraints. The design introduces AI agents as first-pass auditors that reason directly over existing systems of record (Oracle Database 19c and SAN-hosted documents), producing evidence-based findings that can be integrated into current workflows.

The architecture prioritizes governed services, deterministic validation, and reproducible outcomes. Where economic or technical constraints prevent an idealized implementation, those limitations are explicitly stated and deferred with clear closure conditions.

## 2. Architectural Challenge

The challenge is how to implement invoice auditing using an agentic approach under enterprise constraints. In the target environment, invoice audits must be performed under the following non-negotiable conditions:

- Systems of record (Oracle Database 19c and SAN-hosted documents) must remain authoritative and in place
- Data cannot be centralized, duplicated, or moved to external analytical platforms
- Audit outcomes must be defensible, reproducible, and evidence-backed

The remainder of this document focuses on the architecture required to meet these constraints, rather than on business justification or process redesign.


## 3. Design Constraints and Assumptions

### 3.1. Scope

This document defines a practical reference architecture for using AI agents to perform invoice audits when data must remain on-prem and existing enterprise systems are authoritative. The focus is on how agents reason, what tools they are allowed to use, and how results are validated and written back into existing systems.

#### A. Items In Scope

- **1. Agent-driven audit workflows**
  - AI agents execute invoice audits as explicit, step-by-step workflows
  - Agentic workflows are implemented as deterministic, stateful graphs. Control flow, tool availability, and state transitions are predefined.
  - In this use case, LLMs are used for bounded reasoning within these predefined steps, never to autonomously select actions or execution paths.
  - Human review is treated as a first-class step that agents can invoke when low confidence or regulatory rules require it

- **2. MCP tools design**
  - Agents do not access data or systems directly
  - All reads and writes occur through narrowly scoped MCP tools
  - Each MCP tool exposes a single capability, e.g.,
    - Defining audit scope (relevant invoices, contracts, and documents)
    - Retrieving evidence from records and documents
    - Applying deterministic audit and compliance rules
    - Writing approved results back to systems of record, where applicable
  - MCP tools implement authorization, validation, and audit logging

- **3. Interaction with existing systems of record**
  - Oracle Database 19c remains the authoritative source for structured data and audit trails
  - SAN-hosted documents remain the authoritative source for unstructured evidence
  - Any integrations with existing workflow tools (e.g., SAP, Jira) occurs through MCP services

- **4. Search and discovery**
  - After scope is defined, agents use MCP search tools to locate relevant documents and clauses
  - Search may use opensearch (keyword) or embedding-based techniques to speed discovery
  - All extracted text and indexes are non-authoritative and exist only to support access to source documents

- **5. Security and governance**
  - Clear trust boundaries separate agents, MCP tools, and data sources
  - MCP tools enforce least-privilege access and validation
  - All agent actions are traceable to specific tool calls and source evidence
  - (Detailed IAM and network configuration is deferred to OCI security specialists)

- **6. Observability and traceability**
  - Each audit produces a complete execution trace, including agent decisions, MCP calls, evidence, and outcomes
  - Metrics capture latency, escalation rates, and cost per audit
  - Observability supports both operations and audit replay

#### B. Items to be Defined at Implementation

This document does not attempt to address

- Capacity sizing or final SLAs
- IAM and security policy details
- Day-to-day operational runbooks
- Testing and validation mechanics
- Backup and disaster recovery design


### 3.2. Assumptions and Constraints

Unless stated otherwise, this architecture assumes that systems of record remain authoritative, derived artifacts are non-authoritative and governed, hybrid inference is used where required, and all performance and security details are finalized during POC and detailed design.

### 3.3. Architectural Principles

This architecture is guided by the following principles:

1. **Agents are deterministic orchestrators**:   
   Control flow is explicit, LLM reasoning is bounded within predefined steps

2. **Access through MCPs**  
   Agents interact with enterprise systems exclusively through governed MCP tools

3. **Search is not open-ended**  
   Deterministic scoping occurs before any search or retrieval.

4. **Derived artifacts are non-authoritative**  
   Extracted text, indexes, and embeddings support access but never replace systems of record

5. **Reproducibility required**  
   All audit outcomes are traceable to rules, evidence, and versioned execution paths


## 4. High-Level Architecture

### 4.1. Core Components

The architecture is composed of the following core elements:

- **Agent Runtime** (e.g., LangGraph or an OCI equivalent) responsible for executing audit workflows as explicit state graphs and coordinating tool usage
- **MCP services** that expose narrowly-scoped business functions behind governed interfaces
- **On-premises search support** (lexical and vector) used for evidence discovery
- **Hybrid inference** separating local preprocessing from cloud-based planning and reasoning
- **Governed write back** for saving results into existing systems and workflows (where required)


```mermaid
flowchart LR
    A[Agent Runtime] -->|Plans & Tool Calls| B[MCP Capability Layer]

    B --> C[Oracle CMS Capability Service]
    B --> D[Document Evidence Service]
    B --> E[Audit Rules & Validation Service]
    B --> F[Search & Retrieval Service]
    B --> G[Case Management / Write-back Service]

    C --> H[Oracle Database 19c]
    D --> I[SAN Document Store]

    F --> J[Lexical Index]
    F --> K[Vector Index]

    A --> L[Cloud-hosted LLM<br/>Planning & Reasoning]
```

### 4.2. Agent Runtime and Orchestration

The Agent Runtime is responsible for executing invoice audits as deterministic, stateful workflows. Audit logic is encoded as explicit state graphs controlling execution order, tool availability, and escalation points.

**A. Required Orchestration Elements:**

1. **State Management**
   - Audit context maintained as versioned state objects
   - Checkpointing after each MCP service call
   - State includes: current findings, evidence collected, pending validations, decision history

2. **Workflow Graphs**
   - Simple Audit Graph: Linear flow for standard invoice validation
   - Investigation Graph: Branching logic for anomaly investigation
   - Escalation Graph: Human-in-the-loop patterns for exceptions

3. **Execution Patterns**
   
   > Start → Scope Definition → Evidence Gathering → 
   Validation (loop) → Finding Synthesis → Write-back → End
   
4. **Resource Governance** (examples, exact values TBD )
   - Maximum concurrent MCP calls: 10 per workflow
   - Token budget: 50K tokens per audit
   - Memory limits: 1GB working set per active workflow
   - Timeout boundaries: 30s for single MCP calls, 5 minutes for complete audit

5. **Failure and Termination Handling**
   - Explicit handling of MCP tool failures and timeouts
   - Safe workflow termination with partial results when required
   - Clear distinction between retryable errors and escalation 

**B. Optional Orchestration Elements (Illustrative):**

Depending on operational requirements, additional orchestration elements could be introduced, such as:

- Document classification and routing
- Confidence scoring and extraction quality checks
- Policy-driven escalation thresholds
- Post-audit summarization and annotation

## 5. Retrieval Architecture

### 5.1. Retrieval Pipeline

The retrieval pipeline first narrows the search space using structured data before touching unstructured documents.

#### Step 1: Deterministic Scoping
- Query Oracle 19c for transaction boundaries (invoice IDs, vendor codes, date ranges)
- Extract document references from structured metadata
- Apply business rules to identify candidate document collections (e.g., contract versions, amendments, delivery receipts)
- Result: Bounded search space with explicit document IDs and table partitions

#### Step 2: Intelligent Retrieval via SearchAgent

- The SearchAgent selects and orchestrates appropriate MCP tools to gather evidence
- Audit validation and decision making are handled elsewhere


### Document Processing Paths

#### **A. Fast Path (Known Document Type)**

```mermaid
flowchart TD
    A[Agent] -->|"request<br>classification"| B[Classification MCP]
    B -->|invoice type| A
    A -->|extract| C[Structure MCP]
    C --> D[Structured Data]
```


#### **B. Full Processing (Unknown Document)**

```mermaid
flowchart TD
    A[Agent] --> B[Classification MCP]
    B --> C{"Determine Type"}
    C -..-> D[OCR MCP]
    C -..-> E[Structure MCP]
    C -..-> F[Enrichment MCP]
    D -..-> G[Aggregate Given Results*]
    E -..-> G
    F -..-> G
```
*Depending on document type and quality, not all processing steps may be required.

### 5.2. Retrieval Method Selection

Retrieval opts for the simplest mechanism that is sufficient for the task, escalating only as needed.

1. **Keyword Search First** (OpenSearch / OCI Search Service)
   - Used for the majority of audit queries
   - Supports precise boolean logic and filtering
   - Provides highlighting and direct evidence references

2. **Semantic Search as Needed**
   - Called when keyword search confidence falls below a defined threshold
   - Finds additional candidates for downstream validation

3. **Combined Scoring**
   - For example:
     ```
     final_score = α * opensearch_score + β * vector_score + γ * business_rule_boost
     ```


## 6. Document Processing Architecture

Document processing is coordinated by a DocumentProcessingAgent that routes documents and calls the appropriate MCP services based on document type and quality.

### Flowchart

```mermaid
flowchart TD
    SAN["**SAN Storage**<br/>raw PDFs"] --> DPA[DocumentProcessingAgent]
    DPA --> CMCP["**Classification MCP**<br/>(determines doc type)"]
    
    CMCP --> INV[Invoice Path]
    CMCP --> CON[Contract Path]
    CMCP --> REC[Receipt Path]
    
    INV --> PMO["**Parallel MCP Orchestration**<br/>OCR MCP if scanned<br/>Structure Extraction MCP<br/>Enrichment MCP"]
    CON --> PMO
    REC --> PMO
    
    PMO --> QA[Extraction Quality Check]
    
    QA -->|Pass| OS[OpenSearch<br/>Update]
    QA -->|Fail| EA[EscalationAgent]
    
    EA --> CS[Derived Artifacts Cache]
    OS --> CS
```

**Core MCP services include:**

- Document classification and routing
- OCR for scanned documents
- Structure extraction for tables and forms
- Business context enrichment


## 7. Data Flow Architecture

This diagram shows a typical audit execution flow, from initiation through evidence gathering, validation, and write-back, highlighting how agents interact with MCP services and systems of record.

```mermaid
flowchart TD

%% ─────────────────────────────────────────────────────────────
%% AUDIT DATA FLOW (top-to-bottom, subgraph-to-subgraph links)
%% ─────────────────────────────────────────────────────────────

subgraph INIT["INITIATION LAYER"]
  SBJ["Scheduled<br/>Batch Job"]
  EVT["Event<br/>Trigger"]
  ODA["On-Demand<br/>API Call"]
  INIT_BUS(( ))
  SBJ --> INIT_BUS
  EVT --> INIT_BUS
  ODA --> INIT_BUS
end

subgraph RT["AGENT RUNTIME (LangGraph)"]
  AR["Agent Runtime"]
  ST["Audit State:<br/>{invoice_id, vendor, context, findings}"]
  RT_BUS(( ))
  AR --> ST
  ST --> RT_BUS
end

subgraph CAP["CAPABILITY LAYER"]
  subgraph MCP["MCP SERVICES"]
    subgraph SCOPE["Scope MCP"]
      DN["Doc Narrowing"]
    end

    subgraph SEARCH["Search MCP"]
      SA["SearchAgent"]
    end

    subgraph VALID["Validation MCP"]
      BR["Business Rules"]
    end

    RD["Route Decision"]
    DN --> RD
    SA --> RD
    BR --> RD
  end
  CAP_BUS(( ))
  RD --> CAP_BUS
end

subgraph DATA["DATA LAYER"]
  O19["Oracle 19c"]
  OS["OpenSearch"]
  VS["Vector Store"]
  DATA_BUS(( ))
  DATA_BUS --> O19
  DATA_BUS --> OS
  DATA_BUS --> VS
end

subgraph WB["WRITE-BACK FLOW"]
  subgraph WBMCP["Write-Back MCP Service"]
    AT["Audit Trail DB<br/>(Oracle)"]
    WF["Workflow Tool"]
    NS["Notification<br/>Service"]
  end
  WB_BUS(( ))
  WB_BUS --> AT
  WB_BUS --> WF
  WB_BUS --> NS
end

%% ─────────────────────────────────────────
%% Subgraph-to-subgraph links (keep arrows simple)
%% ─────────────────────────────────────────

INIT_BUS --> RT
RT_BUS --> CAP
CAP_BUS --> DATA_BUS
RT_BUS -. "Write-back" .-> WB_BUS
```

---

## 8. Human-in-the-Loop Integration

The system implements human oversight through an EscalationAgent, treating human review as a governed capability invoked only for low-confidence or high-risk findings.

```mermaid
flowchart TD
    AF["Audit Finding"] --> C{"Confidence<br/>below threshold?"}

    C -- "No" --> CONT["Continue"]

    C -- "Yes" --> EA["EscalationAgent"]

    EA --> HPR["Human Policy<br/>Specialist Review"]
    EA --> MCP["Policy / Rules<br/>MCP"]
    EA --> PA["Parallel Agent"]
    EA --> PS["Parallel Search"]


    HPR --> DEC["Decision"]
    MCP --> DEC
    PA --> DEC
    PS --> DEC

    DEC --> CONT
    EA --> AB["Abort"]
```

**Escalation Triggers:** (illustrative)

- Confidence below threshold or material financial variance
- Compliance items requiring formal attestation (e.g., SOX)
- First-time audits for new vendors
- Agent-initiated escalation when iteration limits are reached

**Integration Patterns:**

1. **Synchronous escalation**: blocking for critical validations
2. **Asynchronous escalation**: non-blocking for batch processing
3. **Parallel escalation**: hedging with multiple resolution paths

---

## 9. Example End-to-End Workflow

>Consider a real scenario: **Auditing a $47,832 invoice from ACME Corp for Q4 deliveries**.


**START: Event Trigger**  
New invoice posted to Oracle 19c

↓

| **Step 1: Initialization (Agent Runtime)** |
|-------------------------------------------|
| - Load invoice **INV-2024-8934** |
| - Amount: **$47,832** |
| - Initialize audit state with vendor context |
| _T ≈ 50 ms (illustrative)_ |

↓

| **Step 2: Scope Determination (Scope MCP)** |
|--------------------------------------------|
| - Contract: **C-2024-ACME-078** |
| - Date range: **Oct 1 – Dec 31, 2024** |
| - Related POs: **PO-4521, PO-4578, PO-4599** |
| - Document set: **47 delivery receipts, 3 amendments** |
| _T ≈ 100 ms (illustrative)_ |

↓

| **Step 3: Evidence Gathering (SearchAgent)** |
|---------------------------------------------|
| **Keyword Search** |
| - 31 high-confidence matches |
| **Confidence Check** |
| - Score: **0.72** (below threshold) |
| **Semantic Enhancement** |
| - 5 additional matches |
| _T ≈ 450 ms (illustrative)_ |

↓

| **Step 4: Validation (Validation MCP)** |
|-----------------------------------------|
| **Finding 1:** Payment terms mismatch |
| - Contract: Net-30 |
| - Invoice: Net-45 |
| **Finding 2:** Quantity variance |
| - Ordered: 1,000 |
| - Delivered: 940 |
| - Invoiced: 1,000 |
| _T ≈ 200 ms (illustrative)_ |

↓

| **Step 5: Escalation (Human Review)** |
|--------------------------------------|
| **Decision:** APPROVE with adjustments |
| - Invoice adjustment: **–$3,200** |
| - Accept Net-45 (one-time exception) |
| _T ≈ 3 minutes (illustrative)_ |

↓


| **Step 6: Write-Back (Write-Back MCP)** |
|----------------------------------------|
| - Audit record → Oracle audit_trail |
| - Adjustment → payment system (e.g., SAP) |
| - Notification → AP team |
| _T ≈ 150 ms (illustrative)_ |

↓

**END — Total elapsed time ≈ 3 minutes 45 seconds**


## 10. Security Architecture

### 10.1. Security Design Philosophy

The agent-first invoice auditing system applies defense-in-depth. It clearly separates architectural responsibility from detailed security implementation owned by OCI security teams.

#### Security Architecture Layers

The following layers summarize responsibility boundaries without prescribing implementation details.

1. **Application Layer**  
   - Agent authorization boundaries  
   - MCP service authentication  
   - Audit trail integrity  
   *(Owner: AI Architecture Team)*

2. **Data Layer**  
   - Encryption at rest (Oracle TDE)  
   - Data classification and handling  
   - PII detection and masking  
   *(Owner: Data Security Team, in collaboration with AI)*

3. **Network Layer**  
   - Private endpoints  
   - Service mesh security  
   - Egress controls for cloud-based LLM access  
   *(Owner: Network Security Team)*




### 10.2. AI-Specific Security Considerations

- **Prompt injection controls:** Inputs are structurally validated and classified, and agent execution is constrained by predefined templates and workflow state.

- **Data minimization for cloud inference:** Sensitive fields are removed or abstracted prior to cloud LLM calls, with re-hydration performed only within trusted boundaries.

- **Agent authorization boundaries:** Agents operate under least-privilege access and may invoke only explicitly permitted MCP capabilities.


### 10.3 Collaboration with Security Teams

IAM, identity federation, and fine-grained authorization are designed in collaboration with OCI security and IAM specialists. This proposal identifies architectural touchpoints and responsibility boundaries, without attempting to define detailed security configurations.

## 11. Performance and Observability

### Performance Considerations

The architecture supports tiered performance expectations based on audit complexity, with most standard audits completing quickly and a smaller fraction requiring extended investigation or human review. End-to-end latency is driven primarily by escalation and review workflows rather than by agent execution.

### Observability and Traceability

The architecture enables end-to-end traceability of audit execution, including:
- Agent decision traces and workflow state transitions
- MCP service latency and error metrics
- Cost attribution per audit (e.g., tokens, compute, and storage access)

## Appendix: On-Premises LLM Hosting Constraint

Due primarily to cost considerations and customer adoption realities, fully on-premises hosting of high-quality generative LLMs is not a practical option for such workloads. As a result, this architecture adopts a hybrid inference approach: preprocessing and embeddings remain on-premises, while planning and reasoning use cloud-hosted models with strict input minimization and governance controls. If on-premises models reach comparable quality and reliability at materially lower total cost of ownership, this assumption can be revisited.
