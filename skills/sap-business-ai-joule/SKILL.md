---
name: sap-business-ai-joule
description: >
  SAP Business AI and Joule copilot development skill. Use when integrating SAP AI Core,
  building GenAI Hub scenarios (GPT/Claude/Gemini), extending Joule, using HANA Cloud
  vector engine for RAG, or working with Document Information Extraction. If the user
  mentions Joule, SAP AI Core, GenAI Hub, AI Foundation, or RAG with SAP data, use this skill.
license: MIT
metadata:
  author: SAP Skills Community
  version: "1.0.0"
  last_verified: "2026-03-23"
---

# SAP Business AI & Joule Development

## Related Skills
- `sap-hana-cloud` — Vector engine for embeddings, HANA Cloud as knowledge store
- `sap-rap-comprehensive` — RAP-based data access for grounding AI with SAP data
- `sap-cap-advanced` — CAP MCP plugin for AI-assisted development
- `sap-build-apps` — AI-powered low-code app generation
- `sap-integration-suite-advanced` — AI-assisted mapping in Integration Advisor

## Quick Start

**Choose your AI scenario:**

| Scenario | Service | Entry Point |
|----------|---------|-------------|
| Custom ML model training/serving | AI Core | AI Launchpad → ML Operations |
| LLM orchestration (chat, completion) | Generative AI Hub | AI Core API / orchestration |
| Embed AI in SAP standard apps | Joule | Extension Center / Joule Studio |
| RAG with SAP data | GenAI Hub + HANA Vector | Orchestration service |
| Document extraction | Document Information Extraction | BTP service instance |

**Minimal GenAI Hub call (Python):**

```python
from gen_ai_hub.proxy.core.proxy_clients import get_proxy_client
from gen_ai_hub.proxy.langchain import ChatOpenAI

proxy_client = get_proxy_client('gen-ai-hub')

llm = ChatOpenAI(
    proxy_model_name='gpt-5',
    proxy_client=proxy_client
)

response = llm.invoke("Summarize SAP S/4HANA extensibility options")
print(response.content)
```

## Core Concepts

### SAP AI Core Architecture
- **Resource groups**: Isolated execution environments (multi-tenant)
- **Configurations**: Define which model/pipeline + parameters to use
- **Deployments**: Running model inference endpoints
- **Executions**: One-time training or batch jobs
- **Artifacts**: Models, datasets registered in AI Core

### Generative AI Hub
- **Proxy access**: Unified API for multiple LLM providers (OpenAI, Azure OpenAI, Anthropic, Google, AWS Bedrock)
- **Orchestration service**: Chain LLM calls with grounding, content filtering, templating
- **Prompt registry**: Version-controlled prompt templates
- **Content filtering**: Input/output moderation (hate, self-harm, sexual, violence)

### Joule Architecture
- **Joule Foundations**: Core capabilities (NLU, context management, response generation)
- **Joule Skills**: Discrete capabilities mapped to SAP business actions
- **Extension Center**: Register custom skills for Joule
- **Guided answers**: Structured multi-turn flows for complex tasks

### Vector Engine (HANA Cloud)
- Native `REAL_VECTOR` data type (up to 5000 dimensions)
- Distance functions: `COSINE_SIMILARITY`, `L2DISTANCE`, `INNER_PRODUCT`
- HNSW index for approximate nearest neighbor (ANN)
- Integrated with SAP GenAI Hub embedding models

## Common Patterns

### Pattern 1: Orchestration Service v2 — Templating

Requires `pip install sap-ai-sdk-gen`. Its predecessor, `generative-ai-hub-sdk`, is deprecated.

```python
from gen_ai_hub.orchestration_v2.models.config import ModuleConfig, OrchestrationConfig
from gen_ai_hub.orchestration_v2.models.llm_model_details import LLMModelDetails
from gen_ai_hub.orchestration_v2.models.message import SystemMessage, UserMessage
from gen_ai_hub.orchestration_v2.models.template import PromptTemplatingModuleConfig, Template
from gen_ai_hub.orchestration_v2.service import OrchestrationService

llm = LLMModelDetails(
    name="anthropic--claude-4.6-sonnet",
    params={"max_tokens": 1000, "temperature": 0.2}
)

template = Template(
    template=[
        SystemMessage(content="You are an SAP expert assistant. Answer based on the provided context only."),
        UserMessage(content="Context: {{?context}}\n\nQuestion: {{?question}}")
    ],
    defaults={"context": "No context provided"}
)

prompt_templating = PromptTemplatingModuleConfig(prompt=template, model=llm)
config = OrchestrationConfig(modules=ModuleConfig(prompt_templating=prompt_templating))

service = OrchestrationService(config=config)
response = service.run(
    placeholder_values={
        "context": "S/4HANA supports key user, developer and side-by-side extensibility...",
        "question": "Which extensibility options does S/4HANA support?"
    }
)
print(response.final_result.choices[0].message.content)
```

### Pattern 2: RAG with HANA Cloud Vector Engine

```python
from gen_ai_hub.proxy.core.proxy_clients import get_proxy_client
from gen_ai_hub.proxy.langchain import OpenAIEmbeddings, ChatOpenAI
from hdbcli import dbapi

proxy_client = get_proxy_client('gen-ai-hub')
embeddings = OpenAIEmbeddings(proxy_model_name='text-embedding-3-small', proxy_client=proxy_client)

# 1. Embed the query
query = "How do I create a custom CDS view extension?"
query_vector = embeddings.embed_query(query)

# 2. Search HANA Cloud vector store
conn = dbapi.connect(address='<host>', port=443, user='<user>', password='<pwd>', encrypt=True)
cursor = conn.cursor()
cursor.execute("""
    SELECT TOP 5 "CONTENT",
           COSINE_SIMILARITY("EMBEDDING", TO_REAL_VECTOR(?)) AS score
    FROM "KNOWLEDGE_BASE"
    ORDER BY score DESC
""", [str(query_vector)])
chunks = [row[0] for row in cursor.fetchall()]

# 3. Generate answer with context
llm = ChatOpenAI(proxy_model_name='gpt-5', proxy_client=proxy_client)
context = "\n---\n".join(chunks)
response = llm.invoke(f"Context:\n{context}\n\nQuestion: {query}\n\nAnswer based on context only:")
print(response.content)
```

### Pattern 3: Content Filtering Configuration

Reuses `prompt_templating` from Pattern 1.

```python
from gen_ai_hub.orchestration_v2.models.azure_content_filter import (
    AzureContentSafetyInput, AzureContentSafetyOutput, AzureThreshold
)
from gen_ai_hub.orchestration_v2.models.content_filter import (
    AzureContentSafetyInputFilterConfig, AzureContentSafetyOutputFilterConfig
)
from gen_ai_hub.orchestration_v2.models.content_filtering import (
    FilteringModuleConfig, InputFiltering, OutputFiltering
)

input_filter = AzureContentSafetyInputFilterConfig(config=AzureContentSafetyInput(
    hate=AzureThreshold.ALLOW_SAFE,
    self_harm=AzureThreshold.ALLOW_SAFE,
    sexual=AzureThreshold.ALLOW_SAFE,
    violence=AzureThreshold.ALLOW_SAFE,
    prompt_shield=True
))

output_filter = AzureContentSafetyOutputFilterConfig(config=AzureContentSafetyOutput(
    hate=AzureThreshold.ALLOW_SAFE,
    self_harm=AzureThreshold.ALLOW_SAFE,
    sexual=AzureThreshold.ALLOW_SAFE,
    violence=AzureThreshold.ALLOW_SAFE_LOW
))

config = OrchestrationConfig(modules=ModuleConfig(
    prompt_templating=prompt_templating,
    filtering=FilteringModuleConfig(
        input=InputFiltering(filters=[input_filter]),
        output=OutputFiltering(filters=[output_filter])
    )
))
```

### Pattern 4: RAG in CAP (Node.js)

Uses `cap-llm-plugin` for the HANA similarity search and `@sap-ai-sdk/orchestration` for the model calls.

```javascript
// npm add cap-llm-plugin @sap-ai-sdk/orchestration

// srv/ai-service.js
const cds = require('@sap/cds');

module.exports = class AIService extends cds.ApplicationService {
  async init() {
    const { OrchestrationClient, OrchestrationEmbeddingClient } =
      await import('@sap-ai-sdk/orchestration');

    const embedder = new OrchestrationEmbeddingClient({
      embeddings: { model: { name: 'text-embedding-3-small' } }
    });
    const chat = new OrchestrationClient({
      promptTemplating: {
        model: { name: 'anthropic--claude-4.6-sonnet', params: { max_tokens: 1000 } },
        prompt: {
          template: [
            { role: 'system', content: 'Answer only from this context: {{?context}}' },
            { role: 'user', content: '{{?question}}' }
          ]
        }
      }
    });

    this.on('askQuestion', async (req) => {
      const { question } = req.data;
      const plugin = await cds.connect.to('cap-llm-plugin');

      const embedded = await embedder.embed({ input: question, type: 'query' });
      const [{ embedding }] = embedded.getEmbeddings();

      const matches = await plugin.similaritySearch(
        'KNOWLEDGE_BASE',     // HANA table with embeddings
        'EMBEDDING',          // vector column
        'CONTENT',            // text column
        embedding,
        'COSINE_SIMILARITY',
        5                     // top-k
      );

      const response = await chat.chatCompletion({
        placeholderValues: {
          context: matches.map((m) => m.PAGE_CONTENT).join('\n---\n'),
          question
        }
      });
      return { answer: response.getContent() };
    });

    await super.init();
  }
};
```

**Avoid the plugin's `getRagResponse()`:** It is kept only for backward compatibility. Its successor `getRagResponseWithConfig()` in version 1.5.1 accepts chat models only up to GPT-4o, Claude 3.5 Sonnet and Gemini 1.0 Pro.

### Pattern 5: Joule Custom Skill Definition

```json
{
  "name": "lookup-material",
  "description": "Look up material master data by material number or description",
  "parameters": {
    "type": "object",
    "properties": {
      "materialNumber": {
        "type": "string",
        "description": "SAP material number (e.g., MAT-001)"
      },
      "searchTerm": {
        "type": "string",
        "description": "Free text search term for material description"
      }
    }
  },
  "endpoint": {
    "url": "https://<app>.cfapps.<region>.hana.ondemand.com/api/materials/search",
    "method": "POST",
    "authentication": "OAuth2ClientCredentials"
  }
}
```

## Error Catalog

| Error | Message | Root Cause | Fix |
|-------|---------|------------|-----|
| `401 Unauthorized` | `JWT token validation failed` | AI Core service key expired or wrong | Regenerate service key in BTP Cockpit |
| `429 Too Many Requests` | Rate limit exceeded | Too many LLM calls per minute | Implement retry with exponential backoff; check quota |
| `404 Deployment not found` | `No running deployment` | Model not deployed or deployment scaled to 0 | Check AI Launchpad → Deployments; redeploy |
| `VECTOR_DIM_MISMATCH` | `Dimension mismatch` | Query vector dimensions ≠ stored vector dimensions | Ensure same embedding model for indexing and querying |
| `Content filtered` | `Output blocked by content filter` | Response triggered moderation | Adjust filter thresholds or rephrase prompt |
| `RESOURCE_EXHAUSTED` | `Resource group quota exceeded` | Too many concurrent deployments | Delete unused deployments; request quota increase |

## Performance Tips

1. **Batch embeddings** — Embed documents in batches of 100-500; single calls are 10-50x slower
2. **Cache embeddings** — Store in HANA `REAL_VECTOR` column; never re-embed unchanged content
3. **HNSW index** — Create for vector columns with >10K rows: `CREATE HNSW VECTOR INDEX ON "TABLE"("COL")`
4. **Chunk size** — 512-1024 tokens per chunk for RAG; too small loses context, too large dilutes relevance
5. **Streaming** — Use streaming responses for chat UIs to reduce perceived latency
6. **Model selection** — Use smaller models (GPT-5 mini, Claude Haiku) for classification/extraction; larger for reasoning
7. **Prompt caching** — Orchestration service caches prompt templates; reuse templates with variable substitution
8. **Connection pooling** — Reuse AI Core proxy client instances; don't create per request

## Gotchas

- **Orchestration v1 is retired**: SAP announced its decommissioning for October 2026 (SAP Note 3634540). Import from `gen_ai_hub.orchestration_v2`, not `gen_ai_hub.orchestration`
- **Models retire often**: Keep model names in configuration, and list what your tenant offers in AI Launchpad or with `listModels()` from `@sap-ai-sdk/ai-api`
- **Resource group isolation**: Models deployed in one resource group are NOT accessible from another
- **Token limits**: Orchestration service has max token limits per model; check `max_tokens` in deployment config
- **Embedding model consistency**: If you change embedding model, you MUST re-embed all existing documents
- **GenAI Hub model availability**: Not all models available in all regions; check SAP Discovery Center
- **HANA vector index**: HNSW index build is CPU-intensive; schedule during low-usage periods
- **Joule skill registration**: Custom skills require SAP Extension Center access and admin approval
