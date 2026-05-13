# 第二篇：LangGraph 深入 — 构建生产级 Agent

> 从 State Graph 到 Checkpointer，用 LangGraph 构建可控、可调试、可持久化的 Agent 系统。

---

## 1. 为什么选 LangGraph

在第一篇中我们用纯代码实现了 ReAct Agent，但生产环境需要更多能力：

| 需求 | 纯代码实现 | LangGraph |
|------|-----------|-----------|
| 流程可视化 | ❌ 需自行画图 | ✅ 自动生成流程图 |
| 状态管理 | ❌ 手动维护变量 | ✅ TypedDict 状态自动传递 |
| 条件分支 | ❌ if-else 嵌套 | ✅ 声明式条件路由 |
| 持久化/恢复 | ❌ 需自行实现 | ✅ Checkpointer 内置 |
| 人机协作 | ❌ 需自行实现 | ✅ interrupt + human-in-the-loop |
| 流式输出 | ❌ 需自行实现 | ✅ stream / astream 内置 |

> **与你的经验关联**：LangGraph 是 LangChain 生态的一部分，你已熟悉 LangChain LCEL。LangGraph 可以理解为 LCEL 的"有状态升级版"，从线性 Chain 进化为可循环、可分支的 Graph。

---

## 2. 核心概念

### 2.1 State Graph 架构

```
                    ┌─────────────┐
                    │   START     │
                    └──────┬──────┘
                           │
                    ┌──────▼──────┐
                    │   Agent     │  ← 节点：LLM 推理
                    │  (reason)   │
                    └──────┬──────┘
                           │
                    ┌──────▼──────┐
                    │  条件路由    │  ← 根据输出决定下一步
                    └──┬───────┬──┘
                       │       │
              有工具调用 │       │ 无工具调用
                       │       │
                ┌──────▼──┐  ┌─▼──────────┐
                │  Tools  │  │    END      │
                │ (action)│  └─────────────┘
                └──────┬──┘
                       │
                       └──→ 回到 Agent 节点
```

### 2.2 三个核心要素

```python
from langgraph.graph import StateGraph, START, END
from typing import TypedDict, Annotated
from operator import add

# 1. State — 图中流动的数据
class AgentState(TypedDict):
    messages: Annotated[list, add]  # 消息列表，自动追加
    next_action: str                # 下一步动作

# 2. Node — 处理状态的函数
def agent_node(state: AgentState) -> dict:
    """LLM 推理节点"""
    # ... 调用 LLM
    return {"messages": [new_message]}

def tool_node(state: AgentState) -> dict:
    """工具执行节点"""
    # ... 执行工具
    return {"messages": [tool_result]}

# 3. Edge — 节点间的连接（含条件路由）
def should_continue(state: AgentState) -> str:
    """条件路由：决定下一步"""
    last_message = state["messages"][-1]
    if hasattr(last_message, "tool_calls") and last_message.tool_calls:
        return "tools"
    return "end"
```

---

## 3. 实战：构建 RAG + Tool Agent

将你的 RAG 知识库和其他工具整合到 LangGraph Agent 中。

### 3.1 安装依赖

```bash
pip install langgraph langchain-core langchain-ollama
```

### 3.2 完整代码

```python
"""
LangGraph Agent：集成 RAG 知识库 + 计算器 + 文件读取。
需要: pip install langgraph langchain-core langchain-ollama
"""
from typing import TypedDict, Annotated
from operator import add

from langchain_core.messages import HumanMessage, AIMessage, ToolMessage, BaseMessage
from langchain_core.tools import tool
from langchain_ollama import ChatOllama
from langgraph.graph import StateGraph, START, END
from langgraph.prebuilt import ToolNode


# ============ 1. 定义 State ============

class AgentState(TypedDict):
    messages: Annotated[list[BaseMessage], add]


# ============ 2. 定义 Tools ============

@tool
def search_knowledge_base(query: str) -> str:
    """在本地 RAG 知识库中搜索信息。当需要查找技术文档、项目资料时使用。

    Args:
        query: 搜索查询
    """
    # 实际项目中替换为你的 RAG pipeline 调用
    knowledge = {
        "chromadb": "ChromaDB 是开源向量数据库，适合 AI/ML 开发和 RAG 系统原型验证。",
        "rag": "RAG 通过检索增强生成，结合外部知识库提升 LLM 回答质量。",
        "langgraph": "LangGraph 是 LangChain 生态的状态图框架，用于构建多步 Agent。",
    }
    for key, value in knowledge.items():
        if key in query.lower():
            return value
    return f"未找到关于 '{query}' 的信息，请尝试其他关键词。"


@tool
def calculator(expression: str) -> str:
    """计算数学表达式。当需要做数学运算时使用。

    Args:
        expression: 数学表达式，如 '2 + 3 * 4'
    """
    try:
        result = eval(expression)
        return f"计算结果: {result}"
    except Exception as e:
        return f"计算错误: {e}"


@tool
def read_local_file(file_path: str) -> str:
    """读取本地文件内容。当需要查看配置文件或文档时使用。

    Args:
        file_path: 文件路径
    """
    try:
        with open(file_path, "r", encoding="utf-8") as f:
            content = f.read(2000)  # 限制读取长度
        return content
    except FileNotFoundError:
        return f"文件不存在: {file_path}"
    except Exception as e:
        return f"读取错误: {e}"


tools = [search_knowledge_base, calculator, read_local_file]


# ============ 3. 定义 Nodes ============

# LLM 绑定工具
llm = ChatOllama(model="qwen2.5:7b", temperature=0)
llm_with_tools = llm.bind_tools(tools)


def agent_node(state: AgentState) -> dict:
    """Agent 推理节点：调用 LLM 决定下一步"""
    response = llm_with_tools.invoke(state["messages"])
    return {"messages": [response]}


# 使用 LangGraph 内置的 ToolNode（自动执行工具调用）
tool_node = ToolNode(tools)


# ============ 4. 定义条件路由 ============

def should_continue(state: AgentState) -> str:
    """决定是继续使用工具还是结束"""
    last_message = state["messages"][-1]
    if hasattr(last_message, "tool_calls") and last_message.tool_calls:
        return "tools"
    return "end"


# ============ 5. 构建 Graph ============

def build_agent_graph():
    """构建 Agent 图"""
    graph = StateGraph(AgentState)

    # 添加节点
    graph.add_node("agent", agent_node)
    graph.add_node("tools", tool_node)

    # 添加边
    graph.add_edge(START, "agent")
    graph.add_conditional_edges(
        "agent",
        should_continue,
        {
            "tools": "tools",
            "end": END,
        },
    )
    graph.add_edge("tools", "agent")  # 工具执行后回到 Agent

    return graph.compile()


# ============ 6. 运行 ============

if __name__ == "__main__":
    app = build_agent_graph()

    # 测试 1：知识库检索
    print("=== 测试 1：知识库检索 ===")
    result = app.invoke({
        "messages": [HumanMessage(content="帮我查一下 ChromaDB 的特点")]
    })
    print(result["messages"][-1].content)

    # 测试 2：多工具协作
    print("\n=== 测试 2：多工具协作 ===")
    result = app.invoke({
        "messages": [HumanMessage(content="计算 1024 * 768，然后在知识库中搜索 RAG 的定义")]
    })
    print(result["messages"][-1].content)
```

---

## 4. 条件路由与分支

### 4.1 多分支路由

```python
"""
多分支路由示例：根据用户意图路由到不同处理节点。
"""

def classify_intent(state: AgentState) -> str:
    """意图分类路由"""
    last_message = state["messages"][-1]
    content = last_message.content.lower() if hasattr(last_message, "content") else ""

    if "bug" in content or "缺陷" in content:
        return "bug_handler"
    elif "测试" in content or "test" in content:
        return "test_handler"
    elif "文档" in content or "搜索" in content:
        return "search_handler"
    else:
        return "general"


# 在图中使用多分支
graph = StateGraph(AgentState)
graph.add_node("classifier", classify_node)
graph.add_node("bug_handler", bug_handler_node)
graph.add_node("test_handler", test_handler_node)
graph.add_node("search_handler", search_handler_node)
graph.add_node("general", general_node)

graph.add_conditional_edges(
    "classifier",
    classify_intent,
    {
        "bug_handler": "bug_handler",
        "test_handler": "test_handler",
        "search_handler": "search_handler",
        "general": "general",
    },
)
```

### 4.2 子图（Subgraph）

将复杂流程拆分为可复用的子图：

```python
"""
子图示例：将 RAG 检索流程封装为子图。
"""

class RAGState(TypedDict):
    query: str
    contexts: list[str]
    answer: str


def build_rag_subgraph():
    """RAG 子图：检索 → 重排序 → 生成"""
    rag_graph = StateGraph(RAGState)

    rag_graph.add_node("retrieve", retrieve_node)
    rag_graph.add_node("rerank", rerank_node)
    rag_graph.add_node("generate", generate_node)

    rag_graph.add_edge(START, "retrieve")
    rag_graph.add_edge("retrieve", "rerank")
    rag_graph.add_edge("rerank", "generate")
    rag_graph.add_edge("generate", END)

    return rag_graph.compile()
```

---

## 5. Checkpointer — 状态持久化

Checkpointer 让 Agent 的状态可以保存和恢复，支持：
- **多轮对话**：跨请求保持上下文
- **断点恢复**：Agent 执行到一半可以暂停/恢复
- **Human-in-the-loop**：在关键步骤等待人类确认

### 5.1 使用 MemorySaver

```python
"""
带 Checkpointer 的 Agent：支持多轮对话。
"""
from langgraph.checkpoint.memory import MemorySaver

# 创建内存检查点
checkpointer = MemorySaver()

# 编译图时传入 checkpointer
app = build_agent_graph()  # 使用上面的 build_agent_graph 函数
# 注意：需要在 compile 时传入
graph = StateGraph(AgentState)
# ... 添加节点和边 ...
app = graph.compile(checkpointer=checkpointer)

# 使用 thread_id 维护会话
config = {"configurable": {"thread_id": "session-001"}}

# 第一轮对话
result1 = app.invoke(
    {"messages": [HumanMessage(content="我叫 Stefanie，我是测试开发工程师")]},
    config=config,
)
print(result1["messages"][-1].content)

# 第二轮对话（Agent 记得上一轮的内容）
result2 = app.invoke(
    {"messages": [HumanMessage(content="我叫什么名字？我做什么工作？")]},
    config=config,
)
print(result2["messages"][-1].content)  # 应该能回忆起 Stefanie 和测试开发
```

### 5.2 SQLite Checkpointer（持久化到磁盘）

```python
"""
SQLite Checkpointer：会话状态持久化到磁盘，重启后可恢复。
需要: pip install langgraph-checkpoint-sqlite
"""
from langgraph.checkpoint.sqlite import SqliteSaver

# 持久化到文件
with SqliteSaver.from_conn_string("agent_state.db") as checkpointer:
    app = graph.compile(checkpointer=checkpointer)

    config = {"configurable": {"thread_id": "persistent-session"}}
    result = app.invoke(
        {"messages": [HumanMessage(content="记住这个配置：top_k=5, model=qwen2.5")]},
        config=config,
    )
    # 即使程序重启，thread_id 相同的会话可以恢复
```

---

## 6. Human-in-the-Loop（人机协作）

在 Agent 执行危险操作前（如删除文件、发送邮件），暂停等待人类确认。

```python
"""
Human-in-the-loop 示例：Agent 在执行写操作前暂停等待确认。
"""
from langgraph.graph import StateGraph, START, END
from langgraph.checkpoint.memory import MemorySaver


def agent_node(state):
    # Agent 推理...
    return {"messages": [...], "pending_action": "delete_file:/tmp/test.txt"}


def should_pause(state) -> str:
    """判断是否需要人类确认"""
    if state.get("pending_action", "").startswith("delete"):
        return "human_review"
    return "execute"


# 构建带中断的图
graph = StateGraph(AgentState)
graph.add_node("agent", agent_node)
graph.add_node("execute", execute_node)

graph.add_conditional_edges(
    "agent",
    should_pause,
    {
        "human_review": END,  # 暂停，等待人类输入
        "execute": "execute",
    },
)

app = graph.compile(
    checkpointer=MemorySaver(),
    interrupt_before=["execute"],  # 在 execute 节点前中断
)
```

---

## 7. 流式输出

```python
"""
流式输出：实时展示 Agent 的思考和行动过程。
"""

app = build_agent_graph()

# 流式输出每个节点的更新
for event in app.stream(
    {"messages": [HumanMessage(content="搜索 RAG 的定义并计算 2^10")]},
    stream_mode="updates",
):
    for node_name, node_output in event.items():
        print(f"\n--- {node_name} ---")
        if "messages" in node_output:
            for msg in node_output["messages"]:
                print(f"  [{msg.__class__.__name__}] {msg.content[:200]}")
```

---

## 8. 调试与可视化

### 8.1 图的可视化

```python
# 生成 Mermaid 图（可在 Markdown 中渲染）
app = build_agent_graph()
print(app.get_graph().draw_mermaid())

# 生成 PNG 图片（需要安装 graphviz）
# app.get_graph().draw_png("agent_graph.png")
```

### 8.2 LangSmith 追踪（可选）

```python
import os
os.environ["LANGCHAIN_TRACING_V2"] = "true"
os.environ["LANGCHAIN_API_KEY"] = "your-key"
# 所有 LangGraph 执行将自动追踪到 LangSmith Dashboard
```

> **与你的经验关联**：你已使用 Arize Phoenix + MLflow 做 RAG 追踪。LangSmith 是 LangChain 官方的追踪工具，功能类似但更贴合 Agent 场景。

---

## 9. 练习任务

### 任务 1：基础 LangGraph Agent
- 运行第 3 节的完整代码
- 测试多工具协作场景
- 用 `get_graph().draw_mermaid()` 生成流程图

### 任务 2：多轮对话 Agent
- 使用 MemorySaver 实现多轮对话
- 测试 Agent 是否能记住之前的对话内容
- 尝试不同 thread_id 验证会话隔离

### 任务 3：构建 RAG Agent
- 将你的 rag_2 Pipeline 封装为 LangGraph 子图
- 在主 Agent 中通过条件路由调用 RAG 子图
- 流程：用户问题 → 意图分类 → RAG 检索/直接回答/计算

**交付物**：
- [ ] LangGraph Agent 能正确调用 3+ 工具
- [ ] Checkpointer 多轮对话正常工作
- [ ] 生成 Agent 流程图（Mermaid）

---

## 10. 本篇小结

| 概念 | 说明 |
|------|------|
| **StateGraph** | 有状态的执行图，节点是函数，边是连接 |
| **State** | TypedDict 定义图中流动的数据 |
| **Node** | 处理状态并返回更新的函数 |
| **Conditional Edge** | 根据状态决定下一步走向的路由 |
| **Checkpointer** | 状态持久化，支持多轮对话和断点恢复 |
| **Human-in-the-loop** | 在关键步骤暂停等待人类确认 |
| **Subgraph** | 将复杂流程封装为可复用的子图 |

---

> **上一篇**：[01-agent-fundamentals.md](./01-agent-fundamentals.md) — Agent 基础
>
> **下一篇**：[03-multi-agent.md](./03-multi-agent.md) — Multi-Agent 编排
