# Building AI Agents with LangChain and Azure AI Foundry

This folder contains the hands-on labs and Terraform infrastructure (`hashicorp/azurerm` v5.x) for the **"Building AI Agents with LangChain and Azure AI Foundry"** course. The course covers how to build, secure, orchestrate, and observe AI agents using LangChain v1 / LangGraph on Azure.

## Prerequisites & Setup

1. **Tools required:**
   - [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) (`az login`)
   - [Terraform](https://developer.hashicorp.com/terraform/install) (`>= 1.14`)
   - Python `3.11+` and Jupyter (`pip install -U -r requirements.txt`)
2. **Deploy the Azure infrastructure** (or run the first cell in [`010_langchain_fundamentals.ipynb`](./010_langchain_fundamentals.ipynb)):
   ```bash
   export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
   terraform -chdir=infra init -upgrade
   terraform -chdir=infra apply
   ```
   > On PowerShell: `$env:ARM_SUBSCRIPTION_ID = (az account show --query id -o tsv).Trim()`
3. *(Optional)* Copy [`example.env`](./example.env) to `.env` and set `LANGSMITH_API_KEY` for Lab 11.

## Course Outline

The course is organized as a series of hands-on Jupyter notebooks; once the shared `infra/` stack is deployed in Lab 1, each notebook can be run independently:

1. **[LangChain Fundamentals](./010_langchain_fundamentals.ipynb)** — Deploy Azure AI Foundry (`gpt-5.4` & `Kimi-K2.6`) and supporting services with Terraform (`azurerm` v5), configure both `ChatOpenAI` (`langchain-openai`) and keyless `AzureAIOpenAIApiChatModel` (`langchain-azure-ai` + `DefaultAzureCredential`), and run your first LangChain agent.

2. **[Tools & Function Calling](./020_langchain_tools.ipynb)** — Define custom `@tool` functions, bind them to the model, inspect tool call decisions, and run a ReAct agent with `create_agent`.

3. **[MCP Server — Microsoft Learn Docs](./030_langchain_mcp_server_ms_doc.ipynb)** — Connect an agent to the public Microsoft Learn MCP server (`https://learn.microsoft.com/api/mcp`), discover its tools, and query official Microsoft documentation.

4. **[MCP Server — Web Search](./040_langchain_mcp_server_web_search.ipynb)** — Connect to a remote Open Web Search MCP server over Streamable HTTP (hosted on Azure App Service & Azure Container Apps), compose retry and fallback interceptors, and combine search with webpage fetching.

5. **[Dynamic Sessions — Python & Shell](./050_langchain_dynamic_session_python_shell.ipynb)** — Give agents Hyper-V isolated code execution sandboxes using Azure Container Apps Dynamic Sessions (`PythonLTS` and `Shell` pools), including file upload and inline chart download.

6. **[ACA Sandboxes — Stateful & Network-Isolated Agent MicroVMs](./051_langchain_aca_sandboxes.ipynb)** — Give agents full microVM workspaces using Azure Container Apps Sandboxes, demonstrating live port exposure, deny-by-default egress policies with network audit logs, scale-to-zero suspend/resume, point-in-time snapshots for safe branching, and shared multi-agent volumes.

7. **[Memory with Azure Cosmos DB](./060_langchain_memory.ipynb)** — Persist multi-turn agent state across threads using `CosmosDBSaverSync` backed by serverless Azure Cosmos DB, and manage context windows with `SummarizationMiddleware`.

8. **[Human-in-the-Loop](./070_langchain_human_in_the_loop.ipynb)** — Gate sensitive tool calls with `HumanInTheLoopMiddleware`, then approve or edit proposed actions via `Command(resume=...)` before execution.

9. **[Before & After Model Hooks](./080_langchain_before_after_model.ipynb)** — Run custom `@before_model` and `@after_model` middleware hooks to trim conversation history and block sensitive model outputs.

10. **[Sub-Agents & Orchestration](./100_langchain_sub_agents.ipynb)** — Compose multi-agent systems where a main orchestrator delegates webpage research to stateless sub-agents to prevent context bloat.

11. **[Logging & Observability with LangSmith](./200_langchain_logging_langsmith.ipynb)** — Stream structured lifecycle events locally with `astream_events` and trace end-to-end runs and `@traceable` tools in LangSmith without hardcoding secrets.

## Cleaning Up

To avoid ongoing Azure charges when you finish the labs, destroy the Terraform stack:

```bash
terraform -chdir=infra destroy
```
