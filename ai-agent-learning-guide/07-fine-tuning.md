# 第七篇：模型微调入门 — LoRA / QLoRA / PEFT

> 理解微调原理，掌握用 LoRA 对本地模型进行领域适配的完整流程。

---

## 1. 为什么需要微调

| 方案 | 做法 | 优势 | 局限 |
|------|------|------|------|
| **Prompt Engineering** | 在 Prompt 中给 few-shot 示例 | 零成本，即时生效 | 受限于上下文窗口 |
| **RAG** | 外挂知识库，检索后生成 | 知识可随时更新 | 无法改变模型能力 |
| **微调** | 在特定数据上继续训练 | 深度适配领域知识和风格 | 需要数据和计算资源 |

> **与你的经验关联**：你已掌握 Prompt Engineering 和 RAG，微调是第三种让 LLM 适配特定领域的手段。三者可组合使用：微调提升基础能力 → RAG 补充最新知识 → Prompt 控制输出格式。

### 何时需要微调

| 场景 | 推荐方案 |
|------|---------|
| 需要最新知识 | RAG（你已掌握） |
| 需要特定输出格式 | Prompt Engineering |
| 需要领域专业术语和推理风格 | **微调** |
| 需要提升特定任务的准确率 | **微调** |
| 需要减少幻觉（在特定领域） | **微调 + RAG** |
| 模型对中文理解不够好 | **微调** |

---

## 2. 微调方法全景

### 2.1 全量微调 vs 参数高效微调

```
全量微调（Full Fine-tuning）
├── 更新所有参数（数十亿）
├── 需要巨大显存（7B 模型 ≈ 28GB+）
├── 训练时间长
└── 适合大型团队

参数高效微调（PEFT — Parameter-Efficient Fine-Tuning）
├── LoRA — 低秩适配（最流行）
├── QLoRA — 量化 + LoRA（显存友好）
├── Prefix Tuning — 可学习前缀
├── P-Tuning v2 — 深层提示调优
└── Adapter — 在层间插入小型网络
```

### 2.2 LoRA 原理

```
                    原始权重 W（冻结）
                    ┌──────────┐
            Input → │  W (d×d) │ → Output
                    └──────────┘

                         +

                    LoRA 适配器（可训练）
                    ┌──────┐   ┌──────┐
            Input → │ A(d×r)│ → │ B(r×d)│ → ΔOutput
                    └──────┘   └──────┘
                       ↑           ↑
                    rank r << d（如 r=16, d=4096）

            最终输出 = W·x + α·B·A·x
                             ↑
                       缩放因子（lora_alpha）
```

**关键参数**：
- **rank (r)**：LoRA 矩阵的秩，越大表达能力越强但参数越多。常用 8-64
- **lora_alpha**：缩放因子，通常设为 rank 的 2 倍
- **target_modules**：应用 LoRA 的层（如 q_proj, v_proj, k_proj）
- **可训练参数占比**：通常仅 0.1-1% 的原始参数

### 2.3 QLoRA — 量化 + LoRA

```
QLoRA 流程：
1. 将原始模型量化为 4-bit（NF4 格式）   → 显存从 14GB 降至 ~4GB
2. 在量化模型上应用 LoRA                → 只训练 LoRA 参数
3. 训练时反量化计算梯度                  → 精度损失极小
4. 推理时合并 LoRA 到量化模型            → 无额外推理开销
```

**显存对比**（7B 模型）：

| 方法 | 显存需求 | 你的 8GB 显卡 |
|------|---------|-------------|
| 全量微调 | ~28 GB | ❌ 不可行 |
| LoRA (fp16) | ~14 GB | ❌ 不可行 |
| QLoRA (4-bit) | ~6 GB | ✅ 可行！ |

---

## 3. 数据准备

### 3.1 指令数据集格式

微调用的数据集有几种常见格式：

#### Alpaca 格式

```json
[
    {
        "instruction": "将以下 Bug 描述分类为 product bug、test bug 或 lab issue",
        "input": "Error: NFS mount failed with permission denied. Cluster: staging-01. Stack trace: mount.nfs: access denied",
        "output": "lab issue\n原因分析：NFS 挂载权限被拒绝通常是实验室环境配置问题，非产品代码缺陷。staging 集群的权限配置可能需要重置。"
    },
    {
        "instruction": "将以下 Bug 描述分类为 product bug、test bug 或 lab issue",
        "input": "SyncIQ replication job failed with error: 'Target cluster unreachable'. Jobs affected: 3. Duration: 2h.",
        "output": "product bug\n原因分析：SyncIQ 复制任务在目标集群可达的情况下报告不可达，可能是连接管理或心跳检测的产品代码缺陷。"
    }
]
```

#### ChatML / ShareGPT 格式

```json
[
    {
        "conversations": [
            {"role": "system", "content": "你是一个 Bug 分类专家，擅长根据错误日志判断 Bug 类型。"},
            {"role": "user", "content": "请分类以下 Bug：Error: NFS mount failed with permission denied..."},
            {"role": "assistant", "content": "分类：lab issue\n原因分析：..."}
        ]
    }
]
```

### 3.2 从你的项目中准备数据

```python
"""
从 JIRA 历史数据中提取微调数据集。
基于你在 AI Bug 诊断系统中的数据处理经验。
"""
import json
import csv


def prepare_bug_classification_dataset(
    jira_data_path: str,
    output_path: str,
    format: str = "alpaca",
) -> int:
    """从 JIRA 数据中生成 Bug 分类微调数据集

    Args:
        jira_data_path: JIRA 导出的 CSV 文件
        output_path: 输出 JSON 文件路径
        format: "alpaca" 或 "chatml"

    Returns:
        生成的样本数量
    """
    dataset = []

    with open(jira_data_path, "r", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            # 提取特征（复用你在 AI Bug 诊断中的特征工程思路）
            bug_desc = f"""标题: {row.get('summary', '')}
组件: {row.get('component', '')}
严重级别: {row.get('priority', '')}
错误日志摘要: {row.get('stderr_summary', '')}
堆栈追踪关键词: {row.get('stack_keywords', '')}"""

            label = row.get("resolution_type", "unknown")  # product / test / lab

            if format == "alpaca":
                dataset.append({
                    "instruction": "根据以下 Bug 信息，判断其类型（product bug / test bug / lab issue）并给出分析原因",
                    "input": bug_desc,
                    "output": f"分类: {label}",
                })
            elif format == "chatml":
                dataset.append({
                    "conversations": [
                        {"role": "system", "content": "你是一个 Bug 分类专家。"},
                        {"role": "user", "content": f"请分类以下 Bug：\n{bug_desc}"},
                        {"role": "assistant", "content": f"分类: {label}"},
                    ],
                })

    with open(output_path, "w", encoding="utf-8") as f:
        json.dump(dataset, f, ensure_ascii=False, indent=2)

    return len(dataset)
```

### 3.3 数据质量检查

```python
"""
微调数据集质量检查。
"""


def check_dataset_quality(dataset_path: str) -> dict:
    """检查微调数据集质量"""
    with open(dataset_path) as f:
        data = json.load(f)

    report = {
        "total_samples": len(data),
        "empty_output": 0,
        "short_output": 0,      # < 10 字符
        "long_output": 0,       # > 2000 字符
        "duplicate_input": 0,
        "label_distribution": {},
    }

    inputs_seen = set()
    for item in data:
        output = item.get("output", "")
        inp = item.get("input", "")

        if not output:
            report["empty_output"] += 1
        elif len(output) < 10:
            report["short_output"] += 1
        elif len(output) > 2000:
            report["long_output"] += 1

        if inp in inputs_seen:
            report["duplicate_input"] += 1
        inputs_seen.add(inp)

        # 标签分布
        label = output.split("\n")[0] if output else "empty"
        report["label_distribution"][label] = report["label_distribution"].get(label, 0) + 1

    return report
```

---

## 4. 使用 Unsloth 进行 QLoRA 微调

[Unsloth](https://github.com/unslothai/unsloth) 是最快的 LoRA 微调框架，比标准 HuggingFace 快 2-5 倍，且显存占用更少。

### 4.1 安装

```bash
# 安装 Unsloth（根据 CUDA 版本选择）
pip install unsloth
# 或指定 CUDA 版本
# pip install "unsloth[cu121]"  # CUDA 12.1
```

### 4.2 完整微调脚本

```python
"""
使用 Unsloth + QLoRA 微调 Qwen2.5 模型。
需要: pip install unsloth
注意: 需要 NVIDIA GPU，最少 8GB 显存。
"""
from unsloth import FastLanguageModel
import torch
import json

# ============ 1. 加载模型 ============

model, tokenizer = FastLanguageModel.from_pretrained(
    model_name="unsloth/Qwen2.5-7B-Instruct-bnb-4bit",  # 4-bit 量化版
    max_seq_length=2048,
    dtype=None,  # 自动检测
    load_in_4bit=True,
)

# ============ 2. 配置 LoRA ============

model = FastLanguageModel.get_peft_model(
    model,
    r=16,                    # LoRA rank
    target_modules=[
        "q_proj", "k_proj", "v_proj", "o_proj",
        "gate_proj", "up_proj", "down_proj",
    ],
    lora_alpha=32,           # 缩放因子（通常 = 2 * rank）
    lora_dropout=0.05,
    bias="none",
    use_gradient_checkpointing="unsloth",  # 节省显存
)

# ============ 3. 准备数据 ============

# Alpaca 格式 Prompt 模板
alpaca_template = """Below is an instruction that describes a task, paired with an input that provides further context. Write a response that appropriately completes the request.

### Instruction:
{instruction}

### Input:
{input}

### Response:
{output}"""


def formatting_func(example):
    """将数据集样本格式化为训练 Prompt"""
    return alpaca_template.format(
        instruction=example["instruction"],
        input=example.get("input", ""),
        output=example["output"],
    )


# 加载你的数据集
with open("bug_classification_dataset.json") as f:
    raw_data = json.load(f)

# 转换为 HuggingFace Dataset 格式
from datasets import Dataset
dataset = Dataset.from_list(raw_data)

# ============ 4. 训练 ============

from trl import SFTTrainer
from transformers import TrainingArguments

trainer = SFTTrainer(
    model=model,
    tokenizer=tokenizer,
    train_dataset=dataset,
    formatting_func=formatting_func,
    dataset_text_field=None,
    max_seq_length=2048,
    dataset_num_proc=2,
    packing=True,  # 短序列打包，提高效率
    args=TrainingArguments(
        per_device_train_batch_size=2,
        gradient_accumulation_steps=4,
        warmup_steps=10,
        max_steps=100,          # 小数据集用步数而非 epoch
        # num_train_epochs=3,   # 大数据集用 epoch
        learning_rate=2e-4,
        fp16=not torch.cuda.is_bf16_supported(),
        bf16=torch.cuda.is_bf16_supported(),
        logging_steps=10,
        output_dir="outputs",
        save_steps=50,
        optim="adamw_8bit",
        seed=42,
    ),
)

# 开始训练
trainer_stats = trainer.train()
print(f"训练耗时: {trainer_stats.metrics['train_runtime']:.2f}s")

# ============ 5. 保存模型 ============

# 保存 LoRA 适配器
model.save_pretrained("outputs/bug_classifier_lora")
tokenizer.save_pretrained("outputs/bug_classifier_lora")

# 导出为 GGUF（Ollama 可直接加载）
model.save_pretrained_gguf(
    "outputs/bug_classifier_gguf",
    tokenizer,
    quantization_method="q4_k_m",  # 4-bit 量化
)
```

### 4.3 导入 Ollama 使用

```bash
# 创建 Modelfile
cat > Modelfile << 'EOF'
FROM outputs/bug_classifier_gguf/unsloth.Q4_K_M.gguf

TEMPLATE """{{ if .System }}<|im_start|>system
{{ .System }}<|im_end|>{{ end }}
<|im_start|>user
{{ .Prompt }}<|im_end|>
<|im_start|>assistant
"""

SYSTEM "你是一个 Bug 分类专家，擅长根据错误日志判断 Bug 类型。"
PARAMETER temperature 0.1
PARAMETER top_p 0.9
EOF

# 创建 Ollama 模型
ollama create bug-classifier -f Modelfile

# 测试
ollama run bug-classifier "请分类以下Bug: NFS mount permission denied on staging cluster"
```

---

## 5. 微调评测

```python
"""
微调效果评测：对比微调前后的分类准确率。
"""
import json
import ollama


def evaluate_model(
    model_name: str,
    test_set_path: str,
) -> dict:
    """评测模型在测试集上的表现"""
    with open(test_set_path) as f:
        test_data = json.load(f)

    correct = 0
    total = len(test_data)
    results = []

    for item in test_data:
        prompt = f"""根据以下 Bug 信息，判断其类型（product bug / test bug / lab issue）:

{item['input']}

请只回复分类结果。"""

        response = ollama.chat(
            model=model_name,
            messages=[{"role": "user", "content": prompt}],
        )

        predicted = response["message"]["content"].strip().lower()
        expected = item["output"].split("\n")[0].lower()

        is_correct = expected in predicted
        if is_correct:
            correct += 1

        results.append({
            "input": item["input"][:100],
            "expected": expected,
            "predicted": predicted[:100],
            "correct": is_correct,
        })

    accuracy = correct / max(total, 1)
    return {
        "model": model_name,
        "total": total,
        "correct": correct,
        "accuracy": accuracy,
        "results": results,
    }


# 对比评测
baseline = evaluate_model("qwen2.5:7b", "test_bug_classification.json")
finetuned = evaluate_model("bug-classifier", "test_bug_classification.json")

print(f"基线模型准确率: {baseline['accuracy']:.2%}")
print(f"微调模型准确率: {finetuned['accuracy']:.2%}")
print(f"提升: {finetuned['accuracy'] - baseline['accuracy']:.2%}")
```

---

## 6. 微调最佳实践

| 实践 | 说明 |
|------|------|
| **数据质量 > 数量** | 100 条高质量数据 > 10000 条噪声数据 |
| **先用小数据集验证** | 50-100 条数据跑通流程，再扩大规模 |
| **保留测试集** | 至少 20% 数据用于评测，不参与训练 |
| **监控过拟合** | 训练 loss 下降但验证 loss 上升 = 过拟合 |
| **与 RAG 组合** | 微调模型 + RAG 知识库 = 最佳组合 |
| **版本管理** | 记录每次微调的数据集版本、超参数、结果 |

---

## 7. 练习任务

### 任务 1：数据准备
- 准备一个 50+ 条的 Bug 分类数据集（可模拟数据）
- 使用 `check_dataset_quality` 检查数据质量
- 划分训练集 (80%) 和测试集 (20%)

### 任务 2：QLoRA 微调
- 使用 Unsloth 对 qwen2.5 进行 QLoRA 微调
- 导出 GGUF 并导入 Ollama
- 对比微调前后的分类准确率

### 任务 3：微调 + RAG 组合
- 将微调后的模型作为 RAG 系统的生成引擎
- 对比：原始模型 + RAG vs 微调模型 + RAG
- 使用 rag_eval 评测两种配置的质量差异

**交付物**：
- [ ] Bug 分类数据集 JSON 文件
- [ ] 微调模型可在 Ollama 中运行
- [ ] 微调前后准确率对比报告

---

## 8. 本篇小结

| 概念 | 说明 |
|------|------|
| **LoRA** | 在冻结的权重旁添加低秩矩阵，只训练 ~1% 参数 |
| **QLoRA** | 4-bit 量化 + LoRA，8GB 显卡即可微调 7B 模型 |
| **Unsloth** | 最快的 LoRA 微调框架，比标准实现快 2-5x |
| **Alpaca 格式** | instruction + input + output 的训练数据格式 |
| **GGUF 导出** | 微调后导出为 Ollama 兼容格式 |

---

> **上一篇**：[06-ai-safety.md](./06-ai-safety.md) — AI 安全测试
>
> **下一篇**：[08-learning-plan.md](./08-learning-plan.md) — 8 周学习计划
