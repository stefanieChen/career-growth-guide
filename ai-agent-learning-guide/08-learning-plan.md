# 第八篇：8 周学习计划

> 面向有 RAG 系统开发经验的 Stefanie，系统性掌握 AI Agent 开发、测试与安全全栈技能。

---

## 1. 学习路线总览

```
第 1 周    Agent 基础 + ReAct + Function Calling
第 2 周    LangGraph 深入 + Checkpointer + 流式输出
第 3 周    Multi-Agent 编排 + CrewAI
第 4 周    Agent 记忆系统 + 统一记忆架构
第 5 周    Agent 测试方法论 + 集成到 rag_eval
第 6 周    AI 安全测试 + 红队测试
第 7 周    模型微调（LoRA / QLoRA）
第 8 周    综合项目 + 简历项目产出
```

---

## 2. 分周详细计划

### 第 1 周：Agent 基础

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [01-agent-fundamentals.md](./01-agent-fundamentals.md)，理解 Agent vs RAG | 笔记：Agent 与 RAG 的关系图 |
| 周二 | 实现 ReAct Agent（纯 Python + Ollama） | 能调用 2+ 工具的 ReAct Agent |
| 周三 | 学习 Function Calling：Ollama Tool Calling API | Ollama Function Calling 示例运行成功 |
| 周四 | LangChain Tool 定义：@tool 装饰器 + bind_tools | 将 RAG Pipeline 封装为 LangChain Tool |
| 周五 | 将 rag_2 知识库接入 Agent 作为工具 | Agent 能调用 RAG 检索并回答问题 |

**本周目标**：理解 Agent 范式，能构建带 Tool Calling 的基础 Agent。

**关键资源**：
- [Ollama Tool Calling 文档](https://ollama.com/blog/tool-support)
- [LangChain Tools 教程](https://python.langchain.com/docs/how_to/#tools)

### 第 2 周：LangGraph 深入

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [02-langgraph.md](./02-langgraph.md)，理解 StateGraph 架构 | StateGraph 概念笔记 |
| 周二 | 实现 LangGraph Agent：State + Node + Edge | 基础 LangGraph Agent 运行成功 |
| 周三 | 条件路由与多分支：意图分类 → 不同处理节点 | 多分支路由 Agent |
| 周四 | Checkpointer：MemorySaver + SQLite 持久化 | 多轮对话 Agent（跨请求保持上下文） |
| 周五 | 流式输出 + 图可视化 | Agent 流程 Mermaid 图 |

**本周目标**：掌握 LangGraph，能构建可持久化、可调试的 Agent。

**关键资源**：
- [LangGraph 官方教程](https://langchain-ai.github.io/langgraph/tutorials/)
- [LangGraph Academy](https://academy.langchain.com/courses/intro-to-langgraph)

### 第 3 周：Multi-Agent 编排

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [03-multi-agent.md](./03-multi-agent.md)，理解编排模式 | 四种编排模式笔记 |
| 周二 | 实现 Supervisor 模式：主管 + 3 个专业 Agent | Supervisor Multi-Agent 运行成功 |
| 周三 | 实现 Sequential 模式：代码审查流水线 | 流水线 Agent 运行成功 |
| 周四 | CrewAI 入门：Agent + Task + Crew | CrewAI 示例运行成功 |
| 周五 | **项目**：构建 RAG + Multi-Agent 文档问答助手 | Router → RAG/Code/Analysis Agent |

**本周目标**：能设计和实现 Multi-Agent 协作系统。

**关键资源**：
- [LangGraph Multi-Agent 教程](https://langchain-ai.github.io/langgraph/tutorials/multi_agent/)
- [CrewAI 文档](https://docs.crewai.com/)

### 第 4 周：Agent 记忆系统

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [04-agent-memory.md](./04-agent-memory.md)，理解记忆类型 | 记忆类型对比表 |
| 周二 | 实现短期记忆：滑动窗口 + 摘要记忆 | SummaryMemory 通过测试 |
| 周三 | 实现长期记忆：ChromaDB 语义记忆 | SemanticMemory 存储/检索正常 |
| 周四 | 统一记忆管理器 + 集成到 LangGraph | UnifiedMemory Agent 跨会话记忆正常 |
| 周五 | **项目整合**：完善 RAG Agent，加入完整记忆系统 | 带记忆的 Multi-Agent 文档助手 |

**本周目标**：构建完整的 Agent 记忆架构。

**阶段性里程碑**：第 4 周末，你应该拥有一个完整的 Multi-Agent + Memory 项目，可以作为简历的核心项目。

### 第 5 周：Agent 测试方法论

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [05-agent-testing.md](./05-agent-testing.md)，理解五层评测模型 | Agent 评测指标体系文档 |
| 周二 | 实现工具使用评测：选择准确率、成功率 | evaluate_tool_use 函数通过测试 |
| 周三 | 实现规划质量评测 + 任务完成度评测 | LLM-as-Judge 评测运行成功 |
| 周四 | 设计 Agent 测试集（10+ 用例） | agent_test_set.json |
| 周五 | 将 Agent 评测集成到 rag_eval 框架 | rag_eval 新增 agent metrics |

**本周目标**：建立 Agent 评测体系，扩展 rag_eval。

### 第 6 周：AI 安全测试

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [06-ai-safety.md](./06-ai-safety.md) + OWASP LLM Top 10 | OWASP Top 10 笔记 |
| 周二 | 实现 PromptGuard：注入检测 + 输出过滤 | PromptGuard 拦截率测试 |
| 周三 | 实现 ToolGuard：工具权限控制 | Agent 越权操作被正确拦截 |
| 周四 | 红队测试：运行 10+ 攻击场景 | 红队测试报告 JSON |
| 周五 | 安全评测集成到 rag_eval | rag_eval 新增 safety metrics |

**本周目标**：为 Agent 建立安全防线，具备红队测试能力。

### 第 7 周：模型微调

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [07-fine-tuning.md](./07-fine-tuning.md)，理解 LoRA/QLoRA 原理 | LoRA 原理笔记 |
| 周二 | 数据准备：创建 Bug 分类微调数据集 | bug_classification_dataset.json (50+ 条) |
| 周三 | 安装 Unsloth + 运行 QLoRA 微调 | 微调完成，LoRA 适配器保存成功 |
| 周四 | 导出 GGUF + 导入 Ollama + 评测 | 微调模型在 Ollama 中运行 |
| 周五 | 微调模型 vs 原始模型对比评测 | 准确率对比报告 |

**本周目标**：完成一次完整的微调流程。

### 第 8 周：综合项目 + 产出

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 综合项目整合：RAG + Agent + Memory + Safety | 完整项目代码 |
| 周二 | 项目文档：README + 架构图 + 使用说明 | 项目文档 |
| 周三 | Agent + Safety 评测全套运行 | 评测报告 |
| 周四 | 学习总结 + 简历项目描述撰写 | 简历中 Agent 项目的 STAR 描述 |
| 周五 | GitHub 代码整理 + 模拟面试准备 | 可展示的 GitHub 项目 |

**最终交付物**：一个可展示的 AI Agent 项目，包含 Multi-Agent 协作、记忆系统、安全防护和完整评测。

---

## 3. 里程碑检查

| 时间点 | 检查项 | 状态 |
|--------|--------|------|
| 第 1 周末 | Agent 能调用 RAG 知识库并回答问题 | ☐ |
| 第 2 周末 | LangGraph Agent 支持多轮对话和流式输出 | ☐ |
| 第 3 周末 | Multi-Agent 系统 3+ Agent 协作完成任务 | ☐ |
| 第 4 周末 | **完整 Agent 项目**：Multi-Agent + Memory（可作为简历项目） | ☐ |
| 第 5 周末 | Agent 评测集成到 rag_eval，10+ 测试用例 | ☐ |
| 第 6 周末 | 安全防护 + 红队测试通过，防御率 > 80% | ☐ |
| 第 7 周末 | 微调模型在 Ollama 中运行，准确率有提升 | ☐ |
| 第 8 周末 | 综合项目完成，可在 GitHub 展示，简历描述完成 | ☐ |

---

## 4. 推荐学习资源

### 必读文档

| 资源 | 用途 | 优先级 |
|------|------|--------|
| [LangGraph 官方文档](https://langchain-ai.github.io/langgraph/) | Agent 框架核心 | 🔴 P0 |
| [LangGraph Academy](https://academy.langchain.com/courses/intro-to-langgraph) | 免费视频课程 | 🔴 P0 |
| [Ollama Tool Calling](https://ollama.com/blog/tool-support) | 本地模型工具调用 | 🔴 P0 |
| [CrewAI 文档](https://docs.crewai.com/) | Multi-Agent | 🟡 P1 |
| [OWASP LLM Top 10](https://owasp.org/www-project-top-10-for-large-language-model-applications/) | AI 安全 | 🟡 P1 |
| [Unsloth GitHub](https://github.com/unslothai/unsloth) | 模型微调 | 🟡 P1 |

### 论文（选读）

| 论文 | 关键点 |
|------|--------|
| [ReAct: Synergizing Reasoning and Acting](https://arxiv.org/abs/2210.03629) | Agent 核心范式 |
| [Toolformer](https://arxiv.org/abs/2302.04761) | 教 LLM 使用工具 |
| [AgentBench](https://arxiv.org/abs/2308.03688) | Agent 评测基准 |
| [GAIA Benchmark](https://arxiv.org/abs/2311.12983) | 通用 AI 助手评测 |
| [LoRA](https://arxiv.org/abs/2106.09685) | 低秩适配原理 |

### YouTube 频道

| 频道 | 内容 |
|------|------|
| **Harrison Chase** (LangChain CEO) | LangGraph 官方教程 |
| **Matt Williams** | Ollama 深度使用 |
| **AI Jason** | 中文 AI Agent 教程 |
| **Sam Witteveen** | LangChain / Agent 实战 |

### 社区

- **LangChain Discord** — LangGraph 官方支持
- **Ollama Discord** — 本地模型问题
- **Hugging Face Forums** — 微调相关

---

## 5. 学习建议

### 时间安排

- **每天 1.5~2 小时**：工作日利用晚间时间学习+编码
- **周末加强练习**：至少一个半天用于项目实战
- **总计约 100~130 小时**完成全部 8 周内容

### 学习方法

1. **基于项目**：所有学习围绕一个持续演进的 Agent 项目
2. **复用经验**：RAG 系统作为 Agent Tool，rag_eval 扩展为 Agent 评测
3. **增量开发**：每周在上一周基础上添加新能力
4. **先跑通再优化**：先用最简方案验证，再迭代改进
5. **记录过程**：用 Git 管理代码，README 记录每周进展

### 项目演进路线

```
第 1 周: 基础 Agent（ReAct + Tool Calling）
    ↓ 加入 LangGraph
第 2 周: LangGraph Agent（State + Checkpointer）
    ↓ 加入 Multi-Agent
第 3 周: Multi-Agent 系统（Supervisor + 专业 Agent）
    ↓ 加入记忆
第 4 周: 记忆 Agent（短期 + 长期 + 工作记忆）
    ↓ 加入评测
第 5 周: 可评测 Agent（Agent Metrics in rag_eval）
    ↓ 加入安全
第 6 周: 安全 Agent（PromptGuard + ToolGuard + 红队）
    ↓ 加入微调
第 7 周: 领域适配 Agent（微调模型作为推理引擎）
    ↓ 整合
第 8 周: 生产级 Agent 项目（文档 + 评测 + GitHub）
```

---

## 6. 常见误区

| 误区 | 正确做法 |
|------|---------|
| 追求复杂的 Multi-Agent 架构 | 先验证单 Agent 满足需求，再考虑多 Agent |
| 忽视评测直接开发 | 从第一周就建立评测用例，持续验证 |
| 过度依赖 Agent 自主性 | 关键操作设置 Human-in-the-loop |
| 所有问题都用 Agent 解决 | 简单任务用 RAG/API 即可，Agent 用于复杂任务 |
| 微调数据质量差 | 50 条高质量 > 5000 条噪声 |
| 不做安全测试 | 上线前必须做红队测试 |

---

## 7. 与简历的关联

学习过程中产出的项目可直接用于简历：

| 学习产出 | 简历描述（STAR 格式） |
|---------|---------------------|
| RAG + Agent 文档助手 | "独立设计 Multi-Agent 文档问答系统，集成 RAG 知识库 + 工具调用 + 记忆系统" |
| Agent 评测集成 | "扩展 RAG 评测框架支持 Agent 评测，覆盖工具使用、规划质量、安全性等 5 层指标" |
| 红队测试 | "建立 AI Agent 安全测试体系，覆盖 OWASP LLM Top 10 威胁" |
| 模型微调 | "使用 QLoRA 对 qwen2.5 进行领域微调，Bug 分类准确率提升 X%" |

---

## 附录：系列笔记索引

| # | 文件 | 主题 |
|---|------|------|
| 1 | [01-agent-fundamentals.md](./01-agent-fundamentals.md) | Agent 基础 — ReAct / Tool Use / Function Calling |
| 2 | [02-langgraph.md](./02-langgraph.md) | LangGraph — State Graph / Checkpointer / 流式输出 |
| 3 | [03-multi-agent.md](./03-multi-agent.md) | Multi-Agent — Supervisor / CrewAI / 通信模式 |
| 4 | [04-agent-memory.md](./04-agent-memory.md) | 记忆系统 — 短期 / 长期 / 工作记忆 |
| 5 | [05-agent-testing.md](./05-agent-testing.md) | Agent 测试 — 五层评测 / Benchmark / rag_eval 集成 |
| 6 | [06-ai-safety.md](./06-ai-safety.md) | AI 安全 — Prompt Injection / 红队 / OWASP Top 10 |
| 7 | [07-fine-tuning.md](./07-fine-tuning.md) | 模型微调 — LoRA / QLoRA / Unsloth |
| 8 | [08-learning-plan.md](./08-learning-plan.md) | 学习计划 — 8 周路线图 + 资源推荐 |
