# 第四篇：Agent 记忆系统 — 短期 / 长期 / 工作记忆

> 让 Agent 从"金鱼记忆"进化为"有经验的助手"：构建完整的记忆架构。

---

## 1. 为什么 Agent 需要记忆

没有记忆的 Agent 每次对话都是从零开始。记忆让 Agent 能够：

- **延续对话**：记住用户说过的内容
- **积累经验**：从历史交互中学习
- **个性化服务**：记住用户偏好
- **避免重复**：不重复已完成的工作

> **与你的经验关联**：你在 RAG 系统中实现了 LRU + TTL + Embedding 相似度三级缓存，这本质上就是一种"查询记忆"。Agent Memory 是更系统化的方案。

---

## 2. 记忆类型全景

```
Agent 记忆系统
├── 短期记忆（Short-term Memory）
│   ├── 对话历史（Chat History）
│   ├── 工作暂存区（Scratchpad）
│   └── 上下文窗口管理
│
├── 长期记忆（Long-term Memory）
│   ├── 语义记忆（知识/事实）→ 向量数据库
│   ├── 情景记忆（经历/事件）→ 对话归档
│   └── 用户画像（偏好/习惯）→ 结构化存储
│
└── 工作记忆（Working Memory）
    ├── 当前任务状态
    ├── 中间推理结果
    └── 待办事项列表
```

### 类比你的已有经验

| 记忆类型 | 你已有的实现 | Agent 中的对应 |
|---------|------------|--------------|
| 查询缓存 | LRU + TTL + Embedding 缓存 | 短期记忆 |
| ChromaDB 向量存储 | 文档/代码知识库 | 长期语义记忆 |
| RAG Trace JSON | 每次查询的追踪日志 | 情景记忆 |
| LangGraph State | （将学习） | 工作记忆 |

---

## 3. 短期记忆：对话历史管理

### 3.1 基础对话历史

```python
"""
对话历史管理：滑动窗口 + Token 限制。
"""
from langchain_core.messages import HumanMessage, AIMessage, SystemMessage


class ConversationMemory:
    """滑动窗口对话记忆"""

    def __init__(self, max_messages: int = 20, max_tokens: int = 4000):
        self.messages: list = []
        self.max_messages = max_messages
        self.max_tokens = max_tokens

    def add_message(self, message):
        """添加消息"""
        self.messages.append(message)
        self._trim()

    def _trim(self):
        """修剪超出限制的消息"""
        # 按条数修剪
        if len(self.messages) > self.max_messages:
            # 保留 system message + 最近的消息
            system_msgs = [m for m in self.messages if isinstance(m, SystemMessage)]
            other_msgs = [m for m in self.messages if not isinstance(m, SystemMessage)]
            self.messages = system_msgs + other_msgs[-(self.max_messages - len(system_msgs)):]

    def get_messages(self) -> list:
        """获取当前对话历史"""
        return self.messages.copy()

    def clear(self):
        """清空记忆"""
        self.messages.clear()


# 使用示例
memory = ConversationMemory(max_messages=10)
memory.add_message(SystemMessage(content="你是一个AI助手"))
memory.add_message(HumanMessage(content="你好"))
memory.add_message(AIMessage(content="你好！有什么可以帮助你的？"))
```

### 3.2 摘要记忆

当对话历史太长时，用 LLM 将旧对话压缩为摘要：

```python
"""
摘要记忆：将长对话历史压缩为摘要，保留关键信息。
"""
import ollama


class SummaryMemory:
    """对话摘要记忆"""

    def __init__(self, max_messages: int = 10, model: str = "qwen2.5:7b"):
        self.messages: list = []
        self.summary: str = ""
        self.max_messages = max_messages
        self.model = model

    def add_message(self, message):
        self.messages.append(message)
        if len(self.messages) > self.max_messages:
            self._summarize_and_trim()

    def _summarize_and_trim(self):
        """将旧消息压缩为摘要"""
        # 取前半部分进行摘要
        half = len(self.messages) // 2
        old_messages = self.messages[:half]

        old_text = "\n".join(
            f"{m.__class__.__name__}: {m.content}" for m in old_messages
        )

        prompt = f"""请将以下对话历史压缩为简短摘要，保留关键信息（人名、数字、决定等）：

{old_text}

摘要："""

        response = ollama.chat(
            model=self.model,
            messages=[{"role": "user", "content": prompt}],
        )
        new_summary = response["message"]["content"]

        # 合并历史摘要
        if self.summary:
            self.summary = f"{self.summary}\n{new_summary}"
        else:
            self.summary = new_summary

        # 保留最近的消息
        self.messages = self.messages[half:]

    def get_context(self) -> str:
        """获取完整上下文：摘要 + 最近消息"""
        parts = []
        if self.summary:
            parts.append(f"[历史摘要] {self.summary}")
        for msg in self.messages:
            parts.append(f"{msg.__class__.__name__}: {msg.content}")
        return "\n".join(parts)
```

---

## 4. 长期记忆：向量数据库存储

### 4.1 语义记忆 — 知识存储与检索

```python
"""
基于向量数据库的长期语义记忆。
直接复用你已有的 ChromaDB + bge-m3 经验。
需要: pip install chromadb ollama
"""
import chromadb
import ollama
import json
from datetime import datetime


class SemanticMemory:
    """向量数据库驱动的长期语义记忆"""

    def __init__(self, collection_name: str = "agent_memory"):
        self.client = chromadb.PersistentClient(path="./agent_memory_db")
        self.collection = self.client.get_or_create_collection(
            name=collection_name,
            metadata={"hnsw:space": "cosine"},
        )

    def _embed(self, text: str) -> list[float]:
        """使用 bge-m3 生成 Embedding"""
        response = ollama.embed(model="bge-m3", input=text)
        return response["embeddings"][0]

    def store(self, content: str, metadata: dict = None) -> str:
        """存储一条记忆"""
        doc_id = f"mem_{datetime.now().strftime('%Y%m%d_%H%M%S_%f')}"
        meta = metadata or {}
        meta["timestamp"] = datetime.now().isoformat()
        meta["type"] = meta.get("type", "general")

        self.collection.add(
            ids=[doc_id],
            documents=[content],
            embeddings=[self._embed(content)],
            metadatas=[meta],
        )
        return doc_id

    def recall(self, query: str, top_k: int = 5, type_filter: str = None) -> list[dict]:
        """检索相关记忆"""
        where_filter = {"type": type_filter} if type_filter else None

        results = self.collection.query(
            query_embeddings=[self._embed(query)],
            n_results=top_k,
            where=where_filter,
        )

        memories = []
        for i in range(len(results["ids"][0])):
            memories.append({
                "id": results["ids"][0][i],
                "content": results["documents"][0][i],
                "metadata": results["metadatas"][0][i],
                "distance": results["distances"][0][i],
            })
        return memories

    def forget(self, doc_id: str):
        """删除一条记忆"""
        self.collection.delete(ids=[doc_id])


# 使用示例
memory = SemanticMemory()

# 存储记忆
memory.store("用户偏好：使用 Ollama 本地模型，不使用 OpenAI API", {"type": "preference"})
memory.store("用户正在开发 RAG 知识库系统，使用 ChromaDB + bge-m3", {"type": "context"})
memory.store("上次讨论了 LangGraph 的 Checkpointer 功能", {"type": "conversation"})

# 检索相关记忆
results = memory.recall("用户使用什么向量数据库？")
for r in results:
    print(f"[{r['metadata']['type']}] {r['content']} (距离: {r['distance']:.3f})")
```

### 4.2 情景记忆 — 对话归档

```python
"""
情景记忆：将完整对话存档，支持按时间/主题检索。
"""
import json
from pathlib import Path
from datetime import datetime


class EpisodicMemory:
    """基于文件的情景记忆（对话归档）"""

    def __init__(self, storage_dir: str = "./agent_episodes"):
        self.storage_dir = Path(storage_dir)
        self.storage_dir.mkdir(parents=True, exist_ok=True)

    def save_episode(self, conversation: list, summary: str, tags: list[str] = None):
        """保存一次完整对话"""
        episode = {
            "timestamp": datetime.now().isoformat(),
            "summary": summary,
            "tags": tags or [],
            "messages": [
                {"role": msg.__class__.__name__, "content": msg.content}
                for msg in conversation
            ],
            "message_count": len(conversation),
        }

        filename = f"episode_{datetime.now().strftime('%Y%m%d_%H%M%S')}.json"
        filepath = self.storage_dir / filename
        filepath.write_text(json.dumps(episode, ensure_ascii=False, indent=2))
        return str(filepath)

    def search_episodes(self, keyword: str) -> list[dict]:
        """按关键词搜索历史对话"""
        results = []
        for filepath in self.storage_dir.glob("episode_*.json"):
            episode = json.loads(filepath.read_text())
            if keyword.lower() in episode["summary"].lower():
                results.append(episode)
            elif any(keyword.lower() in tag.lower() for tag in episode["tags"]):
                results.append(episode)
        return sorted(results, key=lambda x: x["timestamp"], reverse=True)
```

---

## 5. 工作记忆：LangGraph State 扩展

工作记忆存储 Agent 当前任务的中间状态，随任务完成而清理。

```python
"""
LangGraph 工作记忆：扩展 State 存储任务中间结果。
"""
from typing import TypedDict, Annotated
from operator import add
from langchain_core.messages import BaseMessage


class AgentWorkingMemory(TypedDict):
    # 对话消息
    messages: Annotated[list[BaseMessage], add]

    # 工作记忆
    current_task: str               # 当前任务描述
    plan: list[str]                 # 执行计划（步骤列表）
    completed_steps: list[str]      # 已完成步骤
    intermediate_results: dict      # 中间结果存储
    scratchpad: str                 # 推理暂存区

    # 长期记忆引用
    relevant_memories: list[str]    # 从长期记忆检索到的相关内容


def planning_node(state: AgentWorkingMemory) -> dict:
    """规划节点：将任务分解为步骤"""
    task = state["current_task"]
    # LLM 生成计划
    plan = [
        "1. 在知识库中检索相关信息",
        "2. 分析检索结果",
        "3. 生成结构化回答",
        "4. 质量自检",
    ]
    return {"plan": plan, "completed_steps": []}


def execution_node(state: AgentWorkingMemory) -> dict:
    """执行节点：执行计划中的下一步"""
    plan = state["plan"]
    completed = state["completed_steps"]
    remaining = [s for s in plan if s not in completed]

    if not remaining:
        return {"scratchpad": "所有步骤已完成"}

    current_step = remaining[0]
    # 执行当前步骤...
    result = f"执行 '{current_step}' 的结果"

    intermediate = state.get("intermediate_results", {})
    intermediate[current_step] = result

    return {
        "completed_steps": [current_step],
        "intermediate_results": intermediate,
        "scratchpad": f"正在执行: {current_step}",
    }
```

---

## 6. 统一记忆架构

将三种记忆整合为一个统一的记忆管理器：

```python
"""
统一记忆管理器：整合短期、长期、工作记忆。
"""


class UnifiedMemory:
    """Agent 统一记忆管理器"""

    def __init__(self):
        self.short_term = SummaryMemory(max_messages=20)
        self.long_term = SemanticMemory(collection_name="agent_long_term")
        self.episodic = EpisodicMemory(storage_dir="./agent_episodes")

    def on_user_message(self, message):
        """处理用户消息时的记忆操作"""
        # 1. 加入短期记忆
        self.short_term.add_message(message)

        # 2. 从长期记忆中检索相关内容
        relevant = self.long_term.recall(message.content, top_k=3)
        return relevant

    def on_agent_response(self, response):
        """Agent 回复时的记忆操作"""
        self.short_term.add_message(response)

    def learn(self, content: str, memory_type: str = "general"):
        """存入长期记忆"""
        self.long_term.store(content, {"type": memory_type})

    def end_conversation(self, summary: str, tags: list[str]):
        """对话结束时归档"""
        self.episodic.save_episode(
            conversation=self.short_term.messages,
            summary=summary,
            tags=tags,
        )

    def get_context_for_llm(self, current_query: str) -> str:
        """为 LLM 准备完整上下文"""
        parts = []

        # 长期记忆
        memories = self.long_term.recall(current_query, top_k=3)
        if memories:
            parts.append("## 相关记忆")
            for m in memories:
                parts.append(f"- {m['content']}")

        # 短期记忆（对话摘要 + 最近消息）
        parts.append("\n## 对话历史")
        parts.append(self.short_term.get_context())

        return "\n".join(parts)
```

---

## 7. LangGraph 中集成记忆

```python
"""
在 LangGraph Agent 中集成统一记忆系统。
"""
from langgraph.graph import StateGraph, START, END
from langgraph.checkpoint.memory import MemorySaver
from langchain_core.messages import HumanMessage, SystemMessage


class MemoryAgentState(TypedDict):
    messages: Annotated[list[BaseMessage], add]
    memory_context: str    # 从记忆系统获取的上下文


# 全局记忆管理器
unified_memory = UnifiedMemory()


def memory_retrieval_node(state: MemoryAgentState) -> dict:
    """记忆检索节点：在 Agent 推理前检索相关记忆"""
    last_msg = state["messages"][-1]
    if hasattr(last_msg, "content"):
        context = unified_memory.get_context_for_llm(last_msg.content)
        # 同时触发记忆存储
        unified_memory.on_user_message(last_msg)
        return {"memory_context": context}
    return {"memory_context": ""}


def agent_with_memory_node(state: MemoryAgentState) -> dict:
    """带记忆的 Agent 推理节点"""
    memory_context = state.get("memory_context", "")

    system_prompt = f"""你是一个有记忆的智能助手。以下是你的记忆：

{memory_context}

请基于记忆和当前对话回答用户问题。如果记忆中有相关信息，请引用。"""

    messages = [SystemMessage(content=system_prompt)] + state["messages"]
    response = llm.invoke(messages)

    # 存入短期记忆
    unified_memory.on_agent_response(response)

    return {"messages": [response]}


def build_memory_agent():
    graph = StateGraph(MemoryAgentState)
    graph.add_node("retrieve_memory", memory_retrieval_node)
    graph.add_node("agent", agent_with_memory_node)

    graph.add_edge(START, "retrieve_memory")
    graph.add_edge("retrieve_memory", "agent")
    graph.add_edge("agent", END)

    return graph.compile(checkpointer=MemorySaver())
```

---

## 8. 记忆系统设计原则

| 原则 | 说明 |
|------|------|
| **选择性存储** | 不是所有对话都值得存入长期记忆，需要判断重要性 |
| **定期清理** | 长期记忆也需要淘汰过时信息（TTL / 访问频率） |
| **隐私安全** | 敏感信息（密码、密钥）不应存入记忆 |
| **一致性** | 同一事实多次存储时需要去重或更新 |
| **检索效率** | 合理设置 top_k 和相似度阈值，避免噪声 |

---

## 9. 练习任务

### 任务 1：语义记忆
- 实现 `SemanticMemory` 类，使用 ChromaDB + bge-m3
- 存入 10 条关于你的项目的记忆
- 测试语义检索的准确性

### 任务 2：摘要记忆
- 实现 `SummaryMemory`，当消息超过 10 条时自动摘要
- 验证摘要后关键信息是否保留

### 任务 3：统一记忆 Agent
- 将统一记忆系统集成到 LangGraph Agent
- 测试跨会话记忆：第一次告诉 Agent 你的名字，关闭后重新打开看是否记得
- 测试记忆检索：存入技术偏好后，问相关问题看 Agent 是否利用记忆

**交付物**：
- [ ] 语义记忆存储和检索正常工作
- [ ] 摘要记忆能正确压缩长对话
- [ ] Agent 能跨会话记住用户信息

---

## 10. 本篇小结

| 记忆类型 | 存储方式 | 生命周期 | 你已有的经验 |
|---------|---------|---------|------------|
| 短期记忆 | 内存（消息列表） | 单次会话 | RAG 查询缓存 |
| 长期语义记忆 | ChromaDB 向量库 | 永久 | 文档向量存储 |
| 情景记忆 | JSON 文件归档 | 永久 | RAG Trace JSON |
| 工作记忆 | LangGraph State | 单次任务 | —（新增） |

---

> **上一篇**：[03-multi-agent.md](./03-multi-agent.md) — Multi-Agent 编排
>
> **下一篇**：[05-agent-testing.md](./05-agent-testing.md) — AI Agent 测试方法论
