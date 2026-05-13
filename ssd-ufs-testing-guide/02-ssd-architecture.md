# 02 — SSD 体系结构与协议

> 理解 SSD 的硬件组成和通信协议，是分析性能瓶颈、定位固件 Bug 的前提。

---

## 2.1 SSD 硬件架构

```
┌─────────────────────────────────────────────────────┐
│                      Host                            │
│              (CPU / OS / File System)                │
└────────────────────┬────────────────────────────────┘
                     │  PCIe / SATA / SAS 接口
┌────────────────────▼────────────────────────────────┐
│                   SSD Controller                     │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌────────┐ │
│  │ Host I/F │ │ FTL Core │ │ ECC      │ │ DRAM   │ │
│  │ (NVMe/   │ │ (地址映射│ │ Engine   │ │Controller│
│  │  SATA)   │ │  GC/WL)  │ │ (LDPC)   │ │        │ │
│  └──────────┘ └──────────┘ └──────────┘ └────────┘ │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐            │
│  │ Flash    │ │ Security │ │ Power    │            │
│  │ Channel  │ │ Engine   │ │ Management│           │
│  │ Controller│ │ (AES)   │ │ (PLP)    │            │
│  └──────────┘ └──────────┘ └──────────┘            │
└────────────────────┬────────────────────────────────┘
          ┌──────────┼──────────┐
          ▼          ▼          ▼
     ┌────────┐ ┌────────┐ ┌────────┐
     │NAND CE0│ │NAND CE1│ │NAND CEn│
     │Die 0   │ │Die 1   │ │Die n   │
     └────────┘ └────────┘ └────────┘
```

### 关键组件

| 组件 | 功能 | 测试关注点 |
|------|------|-----------|
| **Host Interface** | 与主机通信（NVMe/SATA/SAS） | 协议合规、命令解析 |
| **FTL Core** | 地址映射、GC、WL、坏块管理 | 数据一致性、性能稳定性 |
| **ECC Engine** | LDPC 编解码 | 纠错能力、解码延迟 |
| **DRAM Controller** | 缓存映射表和数据 | 掉电保护、缓存一致性 |
| **Flash Channel** | 控制 NAND 读写擦操作 | 多通道并发、时序 |
| **Security Engine** | AES 加解密、TCG Opal | 加密性能、密钥管理 |
| **Power Management** | 电源状态管理、PLP | 掉电数据完整性 |

---

## 2.2 接口与协议栈

### 2.2.1 SATA SSD

```
Host ─── AHCI ─── SATA PHY (6 Gbps) ─── SSD Controller
                   ATA Command Set
```

- **最大带宽**：~600 MB/s（SATA III 6Gbps）
- **队列深度**：1 个命令队列，最大 32 条命令
- **命令集**：ATA Command Set（READ DMA, WRITE DMA, TRIM, SMART 等）
- **适用场景**：消费级、兼容老平台

### 2.2.2 NVMe SSD

```
Host ─── NVMe Driver ─── PCIe PHY ─── SSD Controller
                         NVMe Command Set
```

- **最大带宽**：PCIe Gen3 x4 ~3.5 GB/s, Gen4 x4 ~7 GB/s, Gen5 x4 ~14 GB/s
- **队列深度**：最多 65,535 个 I/O 队列，每队列 65,536 条命令
- **命令集**：NVMe Command Set（Read, Write, Flush, DSM/TRIM, Format NVM 等）
- **适用场景**：高性能消费级/企业级

---

## 2.3 NVMe 协议详解（重点）

### 2.3.1 NVMe 架构概念

```
┌──────────────────────────────────────┐
│              Host Memory              │
│                                      │
│  Admin SQ ──▶ Admin CQ              │
│  I/O SQ 1 ──▶ I/O CQ 1             │
│  I/O SQ 2 ──▶ I/O CQ 2             │
│  ...                                 │
│  I/O SQ n ──▶ I/O CQ m             │
│              (多个 SQ 可共享一个 CQ)  │
│                                      │
│  Doorbell Registers (MMIO)           │
└──────────────────────────────────────┘
```

- **Submission Queue (SQ)**：主机将命令放入 SQ
- **Completion Queue (CQ)**：设备完成后将结果放入 CQ
- **Doorbell**：主机通过写 Doorbell 通知设备有新命令
- **Admin Queue**：管理命令（Identify, Get Log Page, FW Download 等）
- **I/O Queue**：数据命令（Read, Write, Compare, Flush 等）

### 2.3.2 NVMe 命令生命周期

```
1. Host 构建 SQE（Submission Queue Entry, 64 bytes）
2. Host 写 SQ Tail Doorbell → 通知 Controller
3. Controller 从 SQ 取命令 → 解析 → 执行
4. Controller 构建 CQE（Completion Queue Entry, 16 bytes）
5. Controller 写 CQE 到 CQ → 触发 MSI-X 中断
6. Host 处理 CQE → 写 CQ Head Doorbell → 通知 Controller
```

### 2.3.3 常用 NVMe 命令

#### Admin Commands

| Opcode | 命令 | 用途 | 测试重点 |
|--------|------|------|---------|
| 0x06 | Identify | 查询设备/NS 信息 | 返回数据正确性 |
| 0x02 | Get Log Page | 获取 SMART/Error 日志 | 各字段准确性 |
| 0x09 | Set Features | 设置设备特性 | 参数边界、持久化 |
| 0x0A | Get Features | 查询特性 | 与 Set 一致性 |
| 0x10 | FW Download | 下载固件镜像 | 分段下载、校验 |
| 0x11 | FW Commit | 激活固件 | 切换槽位、重启行为 |
| 0x80 | Format NVM | 格式化 | 安全擦除、数据销毁 |

#### I/O Commands

| Opcode | 命令 | 用途 | 测试重点 |
|--------|------|------|---------|
| 0x02 | Read | 读数据 | 正确性、性能 |
| 0x01 | Write | 写数据 | 正确性、WAF |
| 0x04 | Write Uncorrectable | 标记不可纠正 | 后续 Read 应报错 |
| 0x05 | Compare | 比较数据 | 数据匹配/不匹配 |
| 0x08 | Flush | 刷缓存到 NAND | 掉电前数据持久化 |
| 0x09 | DSM (TRIM) | 释放逻辑块 | GC 效率、读返回值 |

### 2.3.4 Namespace

```
NVMe Subsystem
├── Controller 0
│   ├── Namespace 1  (1TB)
│   ├── Namespace 2  (512GB)
│   └── Namespace 3  (Shared)
└── Controller 1
    └── Namespace 3  (Shared)
```

- NVMe 支持多 Namespace，类似 SCSI LUN
- 每个 NS 有独立的 LBA 空间、格式、保护信息
- 测试需覆盖 NS 创建/删除/Attach/Detach 流程

### 2.3.5 NVMe 电源状态

| 状态 | 描述 | 进入延迟 | 退出延迟 |
|------|------|---------|---------|
| PS0 | 全速运行 | - | - |
| PS1-PS2 | 低功耗活跃 | μs 级 | μs 级 |
| PS3-PS4 | 深度低功耗（NOP） | ms 级 | ms 级 |
| L1.2 | PCIe ASPM 低功耗 | 依平台 | 依平台 |

---

## 2.4 SATA 协议要点

### ATA 命令集精选

| 命令 | 用途 | 测试重点 |
|------|------|---------|
| READ DMA EXT | 读数据 | 数据正确性 |
| WRITE DMA EXT | 写数据 | 数据正确性 |
| DATA SET MANAGEMENT (TRIM) | 释放块 | GC 触发 |
| SMART READ DATA | 健康信息 | 属性准确性 |
| SECURITY ERASE | 安全擦除 | 数据不可恢复 |
| DOWNLOAD MICROCODE | 固件升级 | 升级流程 |

### NCQ（Native Command Queuing）
- SATA 的命令排队机制，最大 32 条
- 允许设备重排命令执行顺序以优化性能
- 测试要点：NCQ 满载时的性能、命令优先级

---

## 2.5 PCIe 基础

### 分层架构

```
┌──────────────┐
│ Transaction  │  TLP（事务层包）：Memory Read/Write, Completion
├──────────────┤
│ Data Link    │  DLLP：ACK/NAK, Flow Control
├──────────────┤
│ Physical     │  编码（128b/130b for Gen3+）, 均衡（EQ）
└──────────────┘
```

### 对 SSD 测试的影响
- **链路训练**：Speed/Width negotiation（x1/x2/x4, Gen3/Gen4/Gen5）
- **错误处理**：CRC 错误、超时、AER（Advanced Error Reporting）
- **热插拔**：surprise removal 测试
- **ASPM**：L0s/L1/L1.2 功耗状态转换

---

## 2.6 SSD 固件关键子系统

### 2.6.1 Host Interface Layer (HIL)
- 解析主机命令（NVMe SQE / ATA FIS）
- 管理命令队列、优先级调度
- 返回完成状态

### 2.6.2 Flash Interface Layer (FIL)
- 控制 NAND 通道时序
- 管理 Multi-plane / Multi-die 并发操作
- Program suspend/resume

### 2.6.3 数据路径（Data Path）

```
Host Write:
  Host → PCIe → DRAM Buffer → ECC Encode → NAND Program

Host Read:
  NAND Read → ECC Decode → DRAM Buffer → PCIe → Host
```

### 2.6.4 后台任务

| 任务 | 触发条件 | 测试关注 |
|------|---------|---------|
| GC | Free block 低于阈值 | 前台 IO 延迟影响 |
| Wear Leveling | 擦除次数不均 | 均匀度统计 |
| Read Refresh | 读计数超阈值 | 数据搬移正确性 |
| SMART 统计 | 定期 / 事件触发 | 数值准确性 |
| Thermal Throttling | 温度超限 | 性能降级幅度 |

---

## 2.7 AI 在本章知识中的应用

### ✅ AI 能做的
- **协议模糊测试（Fuzzing）用例生成**：用 AI 生成非法/边界 NVMe 命令组合，提升 robustness 测试覆盖率
- **性能异常检测**：用时序模型（如 LSTM）对 IOPS/延迟曲线建模，自动检测 GC 导致的异常抖动
- **PCIe 链路日志分析**：NLP 模型辅助解析大量 PCIe analyzer trace，定位错误根因
- **SMART 数据趋势预测**：用回归/分类模型预测设备剩余寿命

### ⚠️ AI 的局限性
- **协议合规判定**：NVMe Spec 的合规性是确定性规则，AI 不能替代 spec checker 做最终判定
- **时序精确分析**：ns/μs 级时序问题需要逻辑分析仪 + 人工分析，AI 难以直接介入
- **固件内部逻辑**：Controller 固件是黑盒，AI 无法直接观测 FTL 内部状态（除非有 debug 接口）
- **新协议特性**：NVMe 2.0+ 新特性（ZNS、KV 等）的测试设计仍需人工理解 spec

---

## 本章练习

1. 画出一条 NVMe Read 命令从 SQ 到 CQ 的完整生命周期，标注每一步的数据结构
2. 比较 SATA NCQ 和 NVMe 多队列在并发能力上的差异，解释为什么 NVMe 性能更优
3. 查阅 NVMe Spec，列出 Identify Controller 数据结构中与测试最相关的 5 个字段
4. 解释 PCIe Gen4 x4 的理论最大带宽是如何计算的
