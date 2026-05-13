# 01 — 存储基础理论

> 本章建立存储的底层认知：从 NAND Flash 物理原理到上层逻辑管理，是理解 SSD/UFS 一切行为的基石。

---

## 1.1 存储介质演进

```
磁存储（HDD）──▶ NOR Flash ──▶ NAND Flash ──▶ 3D NAND ──▶ 新型存储（MRAM / PCM / CXL）
                  ↑ 随机读快        ↑ 密度高、成本低
                  ↑ 成本高           ↑ 写/擦需要特殊管理
```

### 为什么 NAND Flash 成为主流
- **高密度、低成本**：单位容量价格远低于 NOR
- **顺序写吞吐高**：适合大数据量存储
- **权衡**：需要复杂的固件管理（FTL、GC、Wear Leveling 等）

---

## 1.2 NAND Flash 物理原理

### 1.2.1 浮栅晶体管（Floating Gate）与电荷捕获（Charge Trap）

```
        ┌─ Control Gate
        │
    ════╪════  ← Oxide 层
        │
    ┌───┴───┐
    │Floating│  ← 存储电荷的浮栅（或 Charge Trap 层）
    │ Gate   │
    └───┬───┘
    ════╪════  ← Tunnel Oxide（隧道氧化层）
        │
   ─────┼─────
   Source    Drain
```

- **编程（Program）**：通过 Fowler-Nordheim 隧穿效应向浮栅注入电子 → 阈值电压升高 → 逻辑"0"
- **擦除（Erase）**：从浮栅释放电子 → 阈值电压降低 → 逻辑"1"
- **读取（Read）**：施加参考电压，判断晶体管是否导通

### 1.2.2 SLC / MLC / TLC / QLC

| 类型 | 每 cell 位数 | 阈值电压状态 | P/E Cycles（典型） | 读延迟 | 应用场景 |
|------|-------------|-------------|-------------------|--------|---------|
| SLC  | 1 bit       | 2           | 50,000 - 100,000  | ~25 μs | 企业级高耐久 |
| MLC  | 2 bits      | 4           | 3,000 - 10,000    | ~50 μs | 企业级/高端消费 |
| TLC  | 3 bits      | 8           | 1,000 - 3,000     | ~75 μs | 消费级主流 |
| QLC  | 4 bits      | 16          | 500 - 1,000       | ~100 μs | 大容量冷存储 |

**关键理解**：位数越多 → 阈值电压区间越窄 → 更容易受干扰 → 需要更强的 ECC → 耐久度越低

### 1.2.3 3D NAND（立体堆叠）

```
         Layer N    ┌──────┐
         Layer N-1  ├──────┤
         ...        ├──────┤
         Layer 2    ├──────┤
         Layer 1    ├──────┤
         Substrate  └──────┘

当前主流：128L → 176L → 232L → 300L+
```

- **优势**：不缩小工艺节点也能提升密度
- **挑战**：层间干扰、工艺缺陷率上升、编程时间增加

---

## 1.3 NAND 组织结构

```
NAND Flash Die
├── Plane 0
│   ├── Block 0
│   │   ├── Page 0  (通常 16KB)
│   │   ├── Page 1
│   │   └── ...
│   ├── Block 1
│   └── ...
├── Plane 1
└── ...
```

### 关键约束（测试工程师必须牢记）

1. **读/写的最小单位是 Page**（通常 4KB - 16KB）
2. **擦除的最小单位是 Block**（通常含 256 - 2048 Pages）
3. **Page 必须按顺序编程**（Lower Page → Upper Page → Extra Page）
4. **已编程的 Page 不能直接覆盖写**，必须先擦除整个 Block

> 这些约束直接决定了 FTL 的复杂度，也是很多测试场景的设计来源。

---

## 1.4 Flash Translation Layer（FTL）

FTL 是 NAND Flash 存储设备的"大脑"，负责将主机看到的逻辑地址（LBA）映射到物理地址（PBA）。

### 1.4.1 为什么需要 FTL

| 主机期望 | NAND 现实 |
|---------|----------|
| 随机读写任意地址 | 只能顺序写、Block 级擦除 |
| 地址空间不变 | 物理单元有寿命 |
| 数据持久可靠 | 会 bit flip、会磨损 |

### 1.4.2 FTL 核心功能

```
┌──────────────────────────────────────────────────┐
│                     FTL                           │
│                                                   │
│  ┌────────────┐  ┌──────────────┐  ┌───────────┐ │
│  │ 地址映射表  │  │ 垃圾回收(GC) │  │ 磨损均衡  │ │
│  │ L2P Table  │  │ Garbage      │  │ Wear      │ │
│  │            │  │ Collection   │  │ Leveling  │ │
│  └────────────┘  └──────────────┘  └───────────┘ │
│                                                   │
│  ┌────────────┐  ┌──────────────┐  ┌───────────┐ │
│  │ 坏块管理   │  │ 掉电恢复     │  │ 读干扰    │ │
│  │ Bad Block  │  │ Power Loss   │  │ Read      │ │
│  │ Management │  │ Recovery     │  │ Disturb   │ │
│  │            │  │              │  │ Management│ │
│  └────────────┘  └──────────────┘  └───────────┘ │
└──────────────────────────────────────────────────┘
```

### 1.4.3 地址映射（Address Mapping）

- **Page-level 映射**：每个 LBA 对应一个物理 Page，灵活但映射表大
- **Block-level 映射**：每个逻辑 Block 对应一个物理 Block，表小但灵活度低
- **Hybrid 映射**：主流方案，结合两者优势（如 Log-block / FAST / DFTL）

### 1.4.4 垃圾回收（Garbage Collection, GC）

```
写入前：
Block A: [Valid][Valid][Invalid][Invalid][Valid][Invalid]

GC 过程：
1. 选择 victim block（Invalid page 最多的 Block）
2. 将 Valid page 搬移到新 Block
3. 擦除 victim block

写入后：
Block A: [Erased - 可用]
Block B: [Valid][Valid][Valid][Free][Free][Free]
```

**对测试的影响**：
- GC 触发时会导致**写延迟抖动（Write Latency Spike）**
- 后台 GC vs 前台 GC 策略不同，行为差异大
- **Write Amplification Factor (WAF)** = 实际写入 NAND 量 / 主机写入量

### 1.4.5 磨损均衡（Wear Leveling）

- **动态磨损均衡**：新数据写入擦除次数最少的 Block
- **静态磨损均衡**：将冷数据从低擦除 Block 搬到高擦除 Block，释放低擦除 Block 给热数据
- **目标**：所有 Block 的 P/E cycles 尽量均匀，延长设备寿命

### 1.4.6 坏块管理（Bad Block Management）

- **出厂坏块**：NAND 制造时标记
- **运行时坏块**：使用过程中 P/E 超限、读干扰等导致
- **管理策略**：坏块表（BBT）、替换块池（Spare Block Pool）

---

## 1.5 ECC（纠错码）

### 为什么需要 ECC
NAND Flash 天然存在 bit 错误：编程干扰、读干扰、数据保持失效、cell 间耦合。
ECC 是保证数据完整性的最后防线。

### 常见 ECC 算法

| 算法 | 纠错能力 | 复杂度 | 应用 |
|------|---------|--------|------|
| Hamming | 1 bit  | 低 | 早期 SLC |
| BCH | 数十 bit | 中 | MLC/TLC |
| LDPC | 数百 bit | 高 | TLC/QLC 主流 |

### LDPC（Low-Density Parity-Check）
- 软判决解码（Soft Decision）：读取多个阈值电压，提供概率信息
- 硬判决 → 软判决 → 更深度软判决（多次 retry）
- **Read Retry**：ECC 解码失败时，调整参考电压重新读取

---

## 1.6 关键存储指标

| 指标 | 含义 | 测试关注点 |
|------|------|-----------|
| IOPS | 每秒 IO 操作数 | 随机读写性能 |
| 吞吐量 (Throughput) | 每秒数据传输量（MB/s） | 顺序读写性能 |
| 延迟 (Latency) | 单次 IO 完成时间 | 尾延迟（P99/P999）|
| WAF | 写放大因子 | 影响寿命和性能 |
| DWPD | 每天全盘写入次数（寿命） | 耐久度 |
| TBW | 总写入字节数（寿命） | 耐久度 |
| UBER | 不可纠正比特错误率 | 数据可靠性 |
| BER | 原始比特错误率 | NAND 质量 |

---

## 1.7 AI 在本章节知识中的应用

### ✅ AI 能做的
- **NAND 缺陷预测**：基于 BER 趋势、P/E cycles 等历史数据，用 ML 模型预测 Block 何时可能失效
- **GC 策略优化**：用强化学习优化 victim block 选择策略，降低 WAF
- **ECC 参数自适应**：基于 NAND 健康状态动态调整 LDPC 解码参数
- **Read Retry 电压优化**：用 ML 预测最优 retry 电压组合，减少 retry 次数

### ⚠️ AI 的局限性
- **物理原理不可替代**：AI 不能改变 NAND 的物理约束（P/E 寿命、编程时间）
- **小样本问题**：新工艺节点/新 NAND 的数据极少，ML 模型泛化困难
- **确定性要求**：存储系统对数据完整性有极高要求，AI 的概率性决策在关键路径上需谨慎
- **实时性要求**：FTL 内部决策在 μs 级别，复杂 ML 推理延迟可能不可接受

---

## 本章练习

1. 画出 SLC/MLC/TLC 的阈值电压分布图，标注参考电压位置
2. 解释为什么 QLC 的 P/E cycles 远低于 SLC
3. 模拟一个 4-Block 的小型 FTL，手工跟踪 10 次随机写操作的地址映射和 GC 触发过程
4. 计算：一个 1TB TLC SSD，Over-Provisioning 为 7%，主机可用容量是多少？
