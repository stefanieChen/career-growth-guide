# 第一篇：AI Agent 基础 — ReAct / Tool Use / Function Calling

> 面向已有 RAG 系统开发经验、熟悉 Python + LangChain 的工程师，从原理到代码掌握 AI Agent 的核心范式。

---

## 1. 什么是 AI Agent

AI Agent 是一种能够**感知环境、做出决策、执行动作**的自主系统。与传统 LLM 调用（输入问题 → 输出答案）不同，Agent 具备：

- **规划能力**：将复杂任务分解为子步骤
- **工具使用**：调用外部 API、数据库、搜索引擎等
- **反思能力**：根据执行结果调整策略
- **记忆**：维护对话历史和长期知识

### Agent 与 RAG 的关系

```
RAG 系统（你已掌握）          Agent 系统（本系列目标）
┌──────────────────┐         ┌──────────────────────────┐
│ 用户问题           │         │ 用户任务                   │
│      ↓             │         │      ↓                     │
│ 检索相关文档        │         │ 规划执行步骤               │
│      ↓             │         │      ↓                     │
│ LLM 生成答案       │         │ 选择并调用工具              │
│      ↓             │         │      ↓                     │
│ 返回答案           │         │ 观察结果 → 决定下一步       │
└──────────────────┘         │      ↓                     │
                              │ 循环直到任务完成            │
                              └──────────────────────────┘
```

**关键区别**：RAG 是单轮检索 → 生成；Agent 是多轮推理 → 行动 → 观察的循环。

> **与你的 RAG 项目结合**：你的 RAG 系统可以作为 Agent 的一个 Tool，Agent 在需要查文档时调用 RAG 检索，在需要执行代码时调用代码运行工具。

---

## 2. ReAct 范式

ReAct（Reasoning + Acting）是最经典的 Agent 范式，核心思想是让 LLM 交替进行**推理**和**行动**。

### 2.1 ReAct 循环

```
用户输入任务
    ↓
┌──────────────────────────────────┐
│  Thought: 我需要先搜索相关信息     │  ← 推理
│  Action: search("Python Agent")  │  ← 行动
│  Observation: 搜索结果...          │  ← 观察
│  Thought: 根据结果，我还需要...     │  ← 推理
│  Action: calculate(42 * 3.14)    │  ← 行动
│  Observation: 131.88              │  ← 观察
│  Thought: 现在我有了所有信息...     │  ← 推理
│  Final Answer: ...                │  ← 输出
└──────────────────────────────────┘
```

### 2.2 ReAct Prompt 模板

```python
REACT_PROMPT = """你是一个有能力使用工具的智能助手。

可用工具:
{tools}

请按以下格式回答:

Question: 用户的问题
Thought: 我需要思考如何解决这个问题
Action: 工具名称[参数]
Observation: 工具返回的结果
... (Thought/Action/Observation 可以重复多次)
Thought: 我已经有了足够的信息
Final Answer: 最终答案

Question: {question}
Thought: """
```

### 2.3 用 Python 实现一个最简 ReAct Agent

```python
"""
最简 ReAct Agent 实现，使用 Ollama 本地模型。
需要: pip install ollama
"""
import re
import ollama


# 定义工具
def search(query: str) -> str:
    """模拟搜索工具"""
    # 实际项目中可接入搜索 API 或你的 RAG 系统
    return f"搜索结果: 关于 '{query}' 的相关信息..."


def calculate(expression: str) -> str:
    """计算器工具"""
    try:
        result = eval(expression)
        return str(result)
    except Exception as e:
        return f"计算错误: {e}"


TOOLS = {
    "search": search,
    "calculate": calculate,
}

TOOLS_DESC = """
- search[query]: 搜索互联网获取信息
- calculate[expression]: 计算数学表达式
"""


def react_agent(question: str, max_steps: int = 5) -> str:
    """ReAct Agent 主循环"""
    prompt = f"""你是一个有能力使用工具的智能助手。

可用工具:
{TOOLS_DESC}

请严格按以下格式回答:
Thought: 你的思考过程
Action: 工具名称[参数]

或者当你已有足够信息时:
Thought: 我已经有了足够的信息
Final Answer: 最终答案

Question: {question}
"""

    for step in range(max_steps):
        response = ollama.chat(
            model="qwen2.5:7b",
            messages=[{"role": "user", "content": prompt}],
        )
        text = response["message"]["content"]
        print(f"\n--- Step {step + 1} ---")
        print(text)

        # 检查是否有最终答案
        if "Final Answer:" in text:
            final = text.split("Final Answer:")[-1].strip()
            return final

        # 解析 Action
        action_match = re.search(r"Action:\s*(\w+)\[(.+?)\]", text)
        if action_match:
            tool_name = action_match.group(1)
            tool_input = action_match.group(2)

            if tool_name in TOOLS:
                observation = TOOLS[tool_name](tool_input)
                prompt += f"\n{text}\nObservation: {observation}\n"
            else:
                prompt += f"\n{text}\nObservation: 未知工具 '{tool_name}'\n"
        else:
            prompt += f"\n{text}\nObservation: 无法解析 Action，请按格式重试\n"

    return "达到最大步骤数，未能完成任务"


if __name__ == "__main__":
    answer = react_agent("上海交通大学成立于哪一年？距今多少年？")
    print(f"\n最终答案: {answer}")
```

---

## 3. Function Calling（函数调用）

Function Calling 是 LLM 与外部世界交互的标准化接口。相比 ReAct 的文本解析方式，Function Calling 提供了**结构化的工具调用协议**。

### 3.1 核心概念

```
传统方式（ReAct）：
LLM 输出文本 → 正则解析 → 调用工具（不稳定，依赖格式）

Function Calling 方式：
LLM 输出结构化 JSON → 直接映射到函数调用（稳定、可靠）
```

### 3.2 工具定义格式

不同提供商的工具定义格式大同小异，核心结构：

```python
tools = [
    {
        "type": "function",
        "function": {
            "name": "get_weather",
            "description": "获取指定城市的天气信息",
            "parameters": {
                "type": "object",
                "properties": {
                    "city": {
                        "type": "string",
                        "description": "城市名称，如：上海",
                    },
                    "unit": {
                        "type": "string",
                        "enum": ["celsius", "fahrenheit"],
                        "description": "温度单位",
                    },
                },
                "required": ["city"],
            },
        },
    }
]
```

### 3.3 Ollama Function Calling 实战

```python
"""
Ollama Function Calling 示例（qwen2.5 支持 Tool Calling）。
需要: pip install ollama
"""
import json
import ollama


# 工具实现
def get_weather(city: str, unit: str = "celsius") -> dict:
    """模拟天气 API"""
    weather_data = {
        "上海": {"temp": 28, "condition": "多云"},
        "北京": {"temp": 32, "condition": "晴"},
        "深圳": {"temp": 35, "condition": "雷阵雨"},
    }
    data = weather_data.get(city, {"temp": 25, "condition": "未知"})
    return {"city": city, "temperature": data["temp"], "unit": unit, "condition": data["condition"]}


def search_knowledge_base(query: str, top_k: int = 3) -> list:
    """
    模拟调用你的 RAG 系统进行检索。
    实际使用时可直接调用 rag_2 的 pipeline.query() 方法。
    """
    return [
        {"content": f"关于 '{query}' 的检索结果 1", "score": 0.95},
        {"content": f"关于 '{query}' 的检索结果 2", "score": 0.87},
    ]


# 工具注册表
TOOL_REGISTRY = {
    "get_weather": get_weather,
    "search_knowledge_base": search_knowledge_base,
}

# 工具定义（Ollama 格式）
tools = [
    {
        "type": "function",
        "function": {
            "name": "get_weather",
            "description": "获取指定城市的天气信息",
            "parameters": {
                "type": "object",
                "properties": {
                    "city": {"type": "string", "description": "城市名称"},
                    "unit": {"type": "string", "enum": ["celsius", "fahrenheit"]},
                },
                "required": ["city"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "search_knowledge_base",
            "description": "在知识库中搜索相关信息，当需要查找文档或技术资料时使用",
            "parameters": {
                "type": "object",
                "properties": {
                    "query": {"type": "string", "description": "搜索查询"},
                    "top_k": {"type": "integer", "description": "返回结果数量"},
                },
                "required": ["query"],
            },
        },
    },
]


def run_agent_with_tools(user_message: str) -> str:
    """带 Function Calling 的 Agent"""
    messages = [{"role": "user", "content": user_message}]

    # 第一次调用：LLM 决定是否需要工具
    response = ollama.chat(
        model="qwen2.5:7b",
        messages=messages,
        tools=tools,
    )

    # 如果 LLM 没有调用工具，直接返回
    if not response["message"].get("tool_calls"):
        return response["message"]["content"]

    # 执行工具调用
    messages.append(response["message"])

    for tool_call in response["message"]["tool_calls"]:
        func_name = tool_call["function"]["name"]
        func_args = tool_call["function"]["arguments"]

        print(f"调用工具: {func_name}({func_args})")

        if func_name in TOOL_REGISTRY:
            result = TOOL_REGISTRY[func_name](**func_args)
        else:
            result = {"error": f"未知工具: {func_name}"}

        # 将工具结果加入对话
        messages.append({
            "role": "tool",
            "content": json.dumps(result, ensure_ascii=False),
        })

    # 第二次调用：LLM 根据工具结果生成最终回答
    final_response = ollama.chat(
        model="qwen2.5:7b",
        messages=messages,
        tools=tools,
    )

    return final_response["message"]["content"]


if __name__ == "__main__":
    # 测试天气查询
    print("=== 天气查询 ===")
    print(run_agent_with_tools("上海今天天气怎么样？"))

    # 测试知识库检索
    print("\n=== 知识库检索 ===")
    print(run_agent_with_tools("帮我查一下 ChromaDB 的特点"))
```

### 3.4 LangChain Tool 定义方式

```python
"""
LangChain 风格的 Tool 定义，与你现有 RAG 项目的 LangChain 依赖兼容。
需要: pip install langchain-core langchain-ollama
"""
from langchain_core.tools import tool
from langchain_ollama import ChatOllama


@tool
def search_rag(query: str) -> str:
    """在 RAG 知识库中搜索相关信息。当用户询问技术文档相关问题时使用此工具。"""
    # 在实际项目中调用你的 RAG pipeline
    return f"RAG 检索结果: 关于 '{query}' 的信息..."


@tool
def run_python_code(code: str) -> str:
    """执行 Python 代码并返回结果。当需要计算或数据处理时使用。"""
    try:
        result = eval(code)
        return str(result)
    except Exception as e:
        return f"执行错误: {e}"


# 将工具绑定到 LLM
llm = ChatOllama(model="qwen2.5:7b")
llm_with_tools = llm.bind_tools([search_rag, run_python_code])

# 调用
response = llm_with_tools.invoke("帮我查一下向量数据库的对比信息")
print(response.tool_calls)  # 结构化的工具调用列表
```

---

## 4. Tool Use 设计原则

### 4.1 工具设计最佳实践

| 原则 | 说明 | 示例 |
|------|------|------|
| **单一职责** | 每个工具只做一件事 | `search` 和 `calculate` 分开，不要合并 |
| **描述清晰** | description 决定 LLM 何时选择此工具 | "搜索技术文档" 比 "搜索" 更好 |
| **参数明确** | 用 enum/required 约束参数 | `unit: enum["celsius", "fahrenheit"]` |
| **错误友好** | 返回有意义的错误信息 | 返回 `{"error": "城市不存在"}` 而非抛异常 |
| **幂等安全** | 读操作随意调用，写操作需确认 | 查询天气可重复，删除文件需确认 |

### 4.2 常见工具类型

```
信息检索类              执行操作类              数据处理类
├── 搜索引擎            ├── 发送邮件            ├── 计算器
├── RAG 知识库检索       ├── 创建 JIRA ticket   ├── 数据分析
├── 数据库查询           ├── 调用 REST API      ├── 文件读写
├── 网页抓取            ├── 执行代码            ├── 格式转换
└── 文件系统浏览         └── 部署操作            └── 图表生成
```

### 4.3 与你的 RAG 项目整合

将现有 RAG Pipeline 封装为 Agent Tool：

```python
"""
将你的 rag_2 RAG Pipeline 封装为 Agent 工具。
"""
from langchain_core.tools import tool


@tool
def query_knowledge_base(question: str, top_n: int = 5) -> str:
    """在本地知识库中检索信息。支持多格式文档和源代码的智能问答。

    Args:
        question: 用户的问题
        top_n: 返回的文档数量
    """
    # 直接导入你的 RAG pipeline
    import sys
    sys.path.insert(0, "../rag_2")
    from src.pipeline import RAGPipeline

    pipeline = RAGPipeline()
    result = pipeline.query(question, top_n=top_n)
    return result["answer"]


@tool
def evaluate_rag_quality(test_set_path: str) -> str:
    """对 RAG 系统运行质量评测。返回 Faithfulness、Hallucination 等指标。

    Args:
        test_set_path: 测试集 JSON 文件路径
    """
    import sys
    sys.path.insert(0, "../rag_eval")
    from src import Evaluator

    evaluator = Evaluator()
    summary = evaluator.run(test_set_path, mode="static")
    return str(summary.aggregated_scores)
```

---

## 5. Agent 架构对比

| 架构 | 特点 | 适用场景 | 复杂度 |
|------|------|---------|-------|
| **ReAct** | 推理 + 行动交替 | 通用任务，工具少（< 5） | ⭐⭐ |
| **Plan-and-Execute** | 先规划再执行 | 复杂多步任务 | ⭐⭐⭐ |
| **ReWOO** | 规划与观察分离 | 减少 LLM 调用次数 | ⭐⭐⭐ |
| **Reflexion** | 执行 → 反思 → 重试 | 需要自我纠错的场景 | ⭐⭐⭐⭐ |
| **Multi-Agent** | 多个专业 Agent 协作 | 复杂系统，分工明确 | ⭐⭐⭐⭐⭐ |

---

## 6. 练习任务

### 任务 1：基础 ReAct Agent
- 运行本篇的 ReAct Agent 代码
- 添加一个新工具 `read_file`，让 Agent 能读取本地文件
- 测试问题："读取 config/settings.yaml 并告诉我当前的 LLM 模型是什么"

### 任务 2：Function Calling Agent
- 运行 Ollama Function Calling 示例
- 添加你的 RAG 知识库作为工具
- 测试问题："在知识库中搜索 ChromaDB 的优缺点，然后帮我总结成 3 条"

### 任务 3：工具设计练习
- 为以下场景设计工具定义（JSON Schema）：
  1. JIRA ticket 创建工具
  2. Bug 分类预测工具（调用你的 AI Bug 诊断系统）
  3. 测试报告查询工具（调用 Test Insights API）

**交付物**：
- [ ] ReAct Agent 能正确调用 3+ 工具
- [ ] Function Calling 能结构化调用 RAG 知识库
- [ ] 完成 3 个工具的 JSON Schema 定义

---

## 7. 本篇小结

| 概念 | 你已有的经验 | 新增的能力 |
|------|------------|-----------|
| LLM 调用 | Ollama + LangChain LCEL | Function Calling / Tool Calling |
| 信息检索 | RAG Pipeline | 将 RAG 作为 Agent Tool |
| 推理模式 | 单轮问答 | ReAct 多轮推理循环 |
| 工具使用 | 无 | 结构化工具定义与调用 |

---

> **下一篇**：[02-langgraph.md](./02-langgraph.md) — LangGraph 深入：构建生产级 Agent
