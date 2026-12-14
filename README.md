# sales-assistant-agent

Salesforce AI **Sales Assistant** reference from [Kahaf Tech](https://www.kahaftech.com) — builds a **pre-call brief** from Opportunity + Account history and logs **Next Step** + a follow-up **Task**. Reps edit before any customer send.

## What it does

| Step | Behavior |
|------|----------|
| 1 | Summarize Opportunity + Account + recent Tasks |
| 2 | Write `Kahaf_Pre_Call_Brief__c` |
| 3 | Set Opportunity `NextStep` (if blank or Auto Apply) |
| 4 | Create a prep Task for the rep |

## Architecture

```
Flow / Agentforce → KahafSalesAssistantInvocable → Queueable → KahafSalesAssistantService
                                                                    │
                                                     Heuristic brief + KahafLlmClient
                                                                    │
                                                                    ▼
                                              Opportunity fields + Task (HITL)
```

## Deploy

```bash
sf org login web --alias kahaf-sandbox
sf project deploy start --source-dir force-app --target-org kahaf-sandbox
sf org assign permset --name Kahaf_Sales_Assistant_Agent --target-org kahaf-sandbox
sf apex run test --class-names KahafSalesAssistantServiceTest,KahafLlmClientTest,KahafAgentConfigTest --wait 20 --target-org kahaf-sandbox
sf apex run --file scripts/apex/briefSampleOpportunity.apex --target-org kahaf-sandbox
```

### Scratch org

```bash
sf org create scratch --definition-file config/project-scratch-def.json --alias kahaf-sales-scratch --set-default
sf project deploy start --source-dir force-app
sf org assign permset --name Kahaf_Sales_Assistant_Agent
```

## Wire a Flow

1. Record-Triggered or screen Flow on **Opportunity**.
2. Action **Kahaf: Prepare Opportunity Brief**.
3. Rep reviews brief + Next Step before outreach.

## LLM providers

Stub/heuristic works offline. Configure Named Credential `Kahaf_LLM` + Custom Metadata **Sales_Assistant** for OpenAI/Claude.

## Guardrails

- No customer send by default
- Reads existing CRM history only
- Rep can edit brief / Next Step / Task before save-to-customer actions

## License

MIT — Kahaf Tech Salesforce AI Agent Pilot reference.
