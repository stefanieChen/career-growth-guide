# 第三篇：Multi-Agent 编排 — 多 Agent 协作系统

> 从单 Agent 走向多 Agent 协作：任务分解、角色分工、通信机制与编排模式。

---

## 1. 为什么需要 Multi-Agent

单个 Agent 在面对复杂任务时的局限：

| 挑战 | 单 Agent | Multi-Agent |
|------|---------|-------------|
| 上下文窗口 | 所有信息挤在一个 Context 中 | 每个 Agent 只关注自己的领域 |
| 专业能力 | 一个 Prompt 难以覆盖所有角色 | 每个 Agent 有专属 System Prompt |
| 复杂度管理 | 工具太多导致选择困难 | 每个 Agent 只绑定相关工具 |
| 质量控制 | 无监督，容易跑偏 | 可设审查 Agent 把关 |
| 并行执行 | 串行处理 | 独立子任务可并行 |

> **与你的经验关联**：类似 PillarBVT 测试框架中不同 Pillar（powerload、upgrade、longevity）各自负责不同测试领域，Multi-Agent 也是让不同 Agent 各司其职。

---

## 2. Multi-Agent 编排模式

### 2.1 四种经典模式

```
1. 顺序流水线（Sequential）      2. 主管分配（Supervisor）

  Agent A → Agent B → Agent C      ┌── Agent A
                                  Supervisor ├── Agent B
                                    │        └── Agent C
                                    ↓
                                  聚合结果

3. 层级委托（Hierarchical）      4. 协作对话（Debate/Discussion）

  Manager                          Agent A ←→ Agent B
  ├── Sub-Manager 1                    ↑         ↑
  │   ├── Worker A                     └────┬────┘
  │   └── Worker B                     Agent C（裁判）
  └── Sub-Manager 2
      └── Worker C

```

### 2.2 模式选择指南

| 模式 | 适用场景 | 你的项目映射 |
|------|---------|-------------|
| **顺序流水线** | 步骤明确的处理链 | RAG: 检索 → 重排序 → 生成 |
| **主管分配** | 一个入口分配到不同处理器 | Test Insights: 数据采集 → 分析 → 报告 |
| **层级委托** | 复杂项目管理 | PillarBVT: Scrum Lead → 各 Pillar Owner |
| **协作对话** | 需要多视角审核 | Code Review: 开发者 + 测试 + 安全 |

---

## 3. LangGraph Multi-Agent 实战

### 3.1 Supervisor 模式

```python
"""
Supervisor Multi-Agent：主管 Agent 协调多个专业 Agent。
需要: pip install langgraph langchain-core langchain-ollama
"""
from typing import TypedDict, Annotated, Literal
from operator import add

from langchain_core.messages import HumanMessage, AIMessage, SystemMessage, BaseMessage
from langchain_ollama import ChatOllama
from langgraph.graph import StateGraph, START, END


# ============ State ============

class MultiAgentState(TypedDict):
    messages: Annotated[list[BaseMessage], add]
    next_agent: str
    final_answer: str


# ============ 专业 Agent 定义 ============

llm = ChatOllama(model="qwen2.5:7b", temperature=0)


def researcher_agent(state: MultiAgentState) -> dict:
    """研究员 Agent：负责信息检索和资料整理"""
    system_msg = SystemMessage(content="""你是一个专业的研究员。
你的职责是：搜索和整理相关信息，提供准确的资料摘要。
请直接输出你的研究结果，格式清晰。""")

    messages = [system_msg] + state["messages"]
    response = llm.invoke(messages)
    return {"messages": [AIMessage(content=f"[研究员] {response.content}")]}


def analyst_agent(state: MultiAgentState) -> dict:
    """分析师 Agent：负责数据分析和趋势判断"""
    system_msg = SystemMessage(content="""你是一个数据分析师。
你的职责是：分析研究员提供的资料，提取关键洞察和趋势。
请基于事实给出分析结论。""")

    messages = [system_msg] + state["messages"]
    response = llm.invoke(messages)
    return {"messages": [AIMessage(content=f"[分析师] {response.content}")]}


def writer_agent(state: MultiAgentState) -> dict:
    """写作 Agent：负责将分析结果整理为最终报告"""
    system_msg = SystemMessage(content="""你是一个技术写作专家。
你的职责是：将研究和分析结果整理为结构清晰、易读的最终报告。
使用 Markdown 格式输出。""")

    messages = [system_msg] + state["messages"]
    response = llm.invoke(messages)
    return {
        "messages": [AIMessage(content=f"[写作] {response.content}")],
        "final_answer": response.content,
    }


def supervisor_agent(state: MultiAgentState) -> dict:
    """主管 Agent：分析任务并决定下一步交给谁"""
    system_msg = SystemMessage(content="""你是一个项目主管，负责协调团队。
你的团队成员有：
- researcher: 研究员，负责搜索和整理信息
- analyst: 分析师，负责数据分析
- writer: 写作者，负责生成最终报告
- FINISH: 任务完成

根据当前对话状态，决定下一步应该交给谁。
只回复一个名字：researcher / analyst / writer / FINISH""")

    messages = [system_msg] + state["messages"]
    response = llm.invoke(messages)
    next_agent = response.content.strip().lower()

    # 简单的路由逻辑
    valid_agents = ["researcher", "analyst", "writer", "finish"]
    if next_agent not in valid_agents:
        # 默认执行顺序：researcher → analyst → writer
        msg_count = len([m for m in state["messages"] if isinstance(m, AIMessage)])
        if msg_count == 0:
            next_agent = "researcher"
        elif msg_count == 1:
            next_agent = "analyst"
        elif msg_count == 2:
            next_agent = "writer"
        else:
            next_agent = "finish"

    return {"next_agent": next_agent}


def route_to_agent(state: MultiAgentState) -> str:
    """根据 supervisor 的决定路由"""
    return state.get("next_agent", "researcher")


# ============ 构建图 ============

def build_supervisor_graph():
    graph = StateGraph(MultiAgentState)

    graph.add_node("supervisor", supervisor_agent)
    graph.add_node("researcher", researcher_agent)
    graph.add_node("analyst", analyst_agent)
    graph.add_node("writer", writer_agent)

    graph.add_edge(START, "supervisor")
    graph.add_conditional_edges(
        "supervisor",
        route_to_agent,
        {
            "researcher": "researcher",
            "analyst": "analyst",
            "writer": "writer",
            "finish": END,
        },
    )

    # 每个 Agent 完成后回到 Supervisor
    graph.add_edge("researcher", "supervisor")
    graph.add_edge("analyst", "supervisor")
    graph.add_edge("writer", "supervisor")

    return graph.compile()


if __name__ == "__main__":
    app = build_supervisor_graph()

    result = app.invoke({
        "messages": [HumanMessage(content="分析 ChromaDB 和 Pinecone 的优劣势，生成一份技术选型报告")],
        "next_agent": "",
        "final_answer": "",
    })

    print("\n=== 最终报告 ===")
    print(result.get("final_answer", result["messages"][-1].content))
```

### 3.2 顺序流水线模式

```python
"""
顺序流水线：适合步骤明确的处理链。
例如：代码审查流水线 = 静态分析 → 安全检查 → 质量评审
"""


def build_review_pipeline():
    """代码审查流水线"""
    graph = StateGraph(MultiAgentState)

    graph.add_node("static_analysis", static_analysis_agent)
    graph.add_node("security_check", security_check_agent)
    graph.add_node("quality_review", quality_review_agent)
    graph.add_node("summarize", summary_agent)

    # 严格顺序执行
    graph.add_edge(START, "static_analysis")
    graph.add_edge("static_analysis", "security_check")
    graph.add_edge("security_check", "quality_review")
    graph.add_edge("quality_review", "summarize")
    graph.add_edge("summarize", END)

    return graph.compile()
```

---

## 4. CrewAI 框架

CrewAI 是一个专注于 Multi-Agent 的高层框架，用角色扮演的方式定义 Agent 团队。

### 4.1 核心概念

```
CrewAI 三要素：
├── Agent  — 定义角色、目标、背景故事
├── Task   — 定义具体任务和期望输出
└── Crew   — 组装 Agent + Task，定义协作模式
```

### 4.2 CrewAI 实战

```python
"""
CrewAI Multi-Agent 示例：AI 技术调研团队。
需要: pip install crewai crewai-tools
"""
from crewai import Agent, Task, Crew, Process
# CrewAI 默认使用 OpenAI，使用 Ollama 需配置 LLM
from langchain_ollama import ChatOllama

llm = ChatOllama(model="qwen2.5:7b", temperature=0)


# ============ 定义 Agents ============

researcher = Agent(
    role="AI 技术研究员",
    goal="深入研究 AI Agent 框架的技术细节和最新进展",
    backstory="""你是一位资深 AI 研究员，专注于 LLM 应用和 Agent 系统。
你擅长阅读论文和技术文档，能快速提炼核心要点。""",
    llm=llm,
    verbose=True,
)

analyst = Agent(
    role="技术分析师",
    goal="分析技术方案的优劣势，给出客观评估",
    backstory="""你是一位有 10 年经验的技术分析师，曾评估过多个 AI 系统。
你擅长从工程落地的角度分析技术方案的可行性。""",
    llm=llm,
    verbose=True,
)

writer = Agent(
    role="技术写作专家",
    goal="将技术分析结果转化为清晰易读的报告",
    backstory="""你是一位技术写作专家，擅长用简洁的语言解释复杂的技术概念。
你的报告以结构清晰、数据充实著称。""",
    llm=llm,
    verbose=True,
)


# ============ 定义 Tasks ============

research_task = Task(
    description="""研究以下 AI Agent 框架：LangGraph、CrewAI、AutoGen。
对每个框架调研：核心架构、主要特点、适用场景、社区活跃度。""",
    expected_output="每个框架的详细技术分析，Markdown 格式",
    agent=researcher,
)

analysis_task = Task(
    description="""基于研究员的调研结果，从以下维度对比分析：
1. 学习曲线
2. 生产环境适用性
3. 与现有 LangChain/Ollama 生态的兼容性
4. 对于有 RAG 系统开发经验的工程师，哪个框架最容易上手""",
    expected_output="对比分析表格 + 推荐建议",
    agent=analyst,
)

report_task = Task(
    description="""将研究和分析结果整合为一份完整的技术选型报告。
包含：摘要、各框架介绍、对比分析、推荐结论。""",
    expected_output="完整的 Markdown 格式技术选型报告",
    agent=writer,
)


# ============ 组装 Crew ============

crew = Crew(
    agents=[researcher, analyst, writer],
    tasks=[research_task, analysis_task, report_task],
    process=Process.sequential,  # 顺序执行
    verbose=True,
)


if __name__ == "__main__":
    result = crew.kickoff()
    print("\n=== 最终报告 ===")
    print(result)
```

---

## 5. Agent 间通信模式

### 5.1 通信方式对比

| 方式 | 机制 | 优点 | 缺点 |
|------|------|------|------|
| **共享状态** | 所有 Agent 读写同一个 State | 简单直接 | 并发冲突风险 |
| **消息传递** | Agent 通过消息队列通信 | 解耦、可异步 | 实现复杂 |
| **黑板模式** | 共享数据区域，Agent 自行读取/写入 | 灵活 | 需要协调机制 |
| **事件驱动** | Agent 发布/订阅事件 | 高度解耦 | 调试困难 |

### 5.2 LangGraph 中的共享状态通信

```python
class SharedState(TypedDict):
    messages: Annotated[list[BaseMessage], add]
    research_notes: str       # 研究员写入
    analysis_result: str      # 分析师写入
    review_feedback: str      # 审核员写入
    iteration_count: int      # 迭代计数

def researcher(state: SharedState) -> dict:
    # 写入 research_notes
    return {"research_notes": "调研结果...", "messages": [...]}

def analyst(state: SharedState) -> dict:
    # 读取 research_notes，写入 analysis_result
    notes = state["research_notes"]
    return {"analysis_result": f"基于调研的分析: {notes}...", "messages": [...]}
```

---

## 6. 实战项目：RAG + Agent 文档问答助手

将你的 RAG 系统升级为 Multi-Agent 文档问答助手：

```
用户问题
    ↓
┌─────────────┐
│ Router Agent │ ← 路由：判断问题类型
└──┬───┬───┬──┘
   │   │   │
   ↓   ↓   ↓
┌────┐ ┌────┐ ┌─────────┐
│RAG │ │Code│ │Analysis │  ← 专业 Agent
│Agent│ │Agent│ │Agent   │
└──┬─┘ └──┬─┘ └────┬────┘
   │      │        │
   └──────┼────────┘
          ↓
   ┌──────────────┐
   │ QA Agent     │  ← 质量审核
   └──────┬───────┘
          ↓
       最终答案
```

```python
"""
Multi-Agent 文档问答助手（架构示意，核心节点实现）。
"""


def router_agent(state):
    """路由 Agent：判断问题类型"""
    question = state["messages"][-1].content

    # 使用 LLM 分类
    classification_prompt = f"""将以下问题分类为：
- rag: 需要查阅文档/知识库
- code: 关于代码实现或调试
- analysis: 需要数据分析或统计

问题: {question}
类别:"""

    response = llm.invoke(classification_prompt)
    category = response.content.strip().lower()

    return {"next_agent": category}


def rag_agent(state):
    """RAG Agent：调用你的 RAG Pipeline"""
    question = state["messages"][-1].content
    # 调用 rag_2 pipeline
    # answer = pipeline.query(question)
    answer = f"[RAG 检索结果] 关于 '{question}' 的信息..."
    return {"messages": [AIMessage(content=answer)]}


def code_agent(state):
    """代码 Agent：分析代码问题"""
    question = state["messages"][-1].content
    system_prompt = "你是一个代码专家，擅长分析和调试 Python 代码。"
    response = llm.invoke([
        SystemMessage(content=system_prompt),
        HumanMessage(content=question),
    ])
    return {"messages": [AIMessage(content=f"[代码分析] {response.content}")]}


def qa_agent(state):
    """QA Agent：审核答案质量"""
    all_messages = state["messages"]
    review_prompt = f"""审核以下回答的质量：
- 是否准确
- 是否完整
- 是否有幻觉

回答内容: {all_messages[-1].content}

如果质量合格，输出 APPROVED。否则输出需要改进的地方。"""

    response = llm.invoke(review_prompt)
    return {"messages": [AIMessage(content=f"[QA 审核] {response.content}")]}
```

---

## 7. 练习任务

### 任务 1：Supervisor Multi-Agent
- 运行第 3.1 节的 Supervisor 模式代码
- 修改任务为："分析 Stefanie 的简历，给出 AI Agent 岗位的匹配度评估"

### 任务 2：CrewAI 团队
- 安装 CrewAI 并运行第 4.2 节的代码
- 创建一个 3 人团队：研究员 + 测试工程师 + 报告撰写者
- 任务："对 rag_2 项目进行代码质量评估"

### 任务 3：RAG + Multi-Agent
- 实现第 6 节的 Multi-Agent 文档问答助手
- 将你的 rag_2 Pipeline 接入 RAG Agent
- 测试路由是否正确分发到不同 Agent

**交付物**：
- [ ] Supervisor 模式 3 个 Agent 协作完成任务
- [ ] CrewAI 团队能生成完整报告
- [ ] RAG + Multi-Agent 助手能正确路由和回答

---

## 8. 本篇小结

| 模式 | 核心思想 | 框架支持 |
|------|---------|---------|
| **Supervisor** | 主管分配任务给专业 Agent | LangGraph |
| **Sequential** | 流水线顺序执行 | LangGraph / CrewAI |
| **Hierarchical** | 多级委托 | CrewAI (hierarchical process) |
| **Debate** | 多视角讨论 | 自定义 LangGraph |

---

> **上一篇**：[02-langgraph.md](./02-langgraph.md) — LangGraph 深入
>
> **下一篇**：[04-agent-memory.md](./04-agent-memory.md) — Agent 记忆系统
