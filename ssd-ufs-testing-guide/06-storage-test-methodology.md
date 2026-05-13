# 06 — 存储专项测试方法

> 本章深入存储领域特有的测试场景：性能测试、可靠性测试、合规测试、安全测试。
> 每个场景都有明确的测试策略、方法和评判标准。

---

## 6.1 功能测试

### 6.1.1 数据正确性测试

**核心原则**：写入的数据必须在任何情况下被正确读回。

```
基本模式：
1. 写入已知数据模式（Pattern）到指定 LBA 范围
2. 读回数据
3. 逐字节比较

常用数据模式：
├── 全 0x00 / 全 0xFF
├── 递增模式（0x00, 0x01, 0x02, ...）
├── 棋盘格（0xAA / 0x55 交替）
├── 随机数据（带 seed 可重现）
├── LBA 地址作为数据内容
└── 可压缩/不可压缩数据（测试 Controller 内部压缩）
```

**场景覆盖矩阵**：

| 场景 | 描述 | 关注点 |
|------|------|--------|
| 顺序写 → 顺序读 | 最基本 | 数据路径完整性 |
| 随机写 → 随机读 | FTL 映射 | 地址映射正确性 |
| 写 → GC → 读 | GC 后数据 | GC 数据搬移正确性 |
| 写 → 掉电 → 读 | 掉电恢复 | 持久化数据完整性 |
| 写 → FW 升级 → 读 | 跨版本 | 映射表兼容性 |
| 多 NS/LU 交叉写读 | 隔离性 | 数据不串扰 |
| 写 → TRIM → 读 | TRIM 后 | 已释放块读返回值 |
| 边界 LBA 写读 | 起止边界 | 地址计算 |

### 6.1.2 命令功能测试

以 NVMe 为例，每条命令需要覆盖：

```
正常功能 ──▶ 参数边界 ──▶ 异常参数 ──▶ 并发/交错 ──▶ 状态依赖
```

**NVMe Admin Command 测试要点**：

| 命令 | 测试要点 |
|------|---------|
| Identify Controller | 所有字段与 Spec 一致 |
| Identify Namespace | 各 NS 信息独立正确 |
| Get/Set Features | 每个 Feature ID 的 get/set 一致性、持久化、边界值 |
| Get Log Page | SMART 各字段递增逻辑、Error Log 格式 |
| FW Download/Commit | 分段下载、slot 切换、Activate Action 各类型 |
| Format NVM | User Data Erase, Crypto Erase, Block Erase |
| Namespace Management | Create/Delete/Attach/Detach 全流程 |

### 6.1.3 电源管理测试

```
NVMe 电源状态测试矩阵：

PS0 ←→ PS1 ←→ PS2 ←→ PS3 ←→ PS4
 ↕              ↕              ↕
L0  ←→  L0s  ←→  L1  ←→  L1.2

测试要点：
├── 各状态间转换的延迟是否符合声明值
├── 低功耗状态下功耗是否达标
├── 退出低功耗后第一条命令的响应时间
├── Autonomous Power State Transition (APST)
└── 异常：低功耗状态中发送命令的处理
```

**UFS 电源管理**：

```
Active ←→ Sleep ←→ PowerDown ←→ DeepSleep (UFS 3.1+)
                                  ↕
                              Hibernate (UniPro)

测试要点：
├── bActiveICCLevel 各等级功耗
├── Sleep/PowerDown 进入退出时间
├── Hibernate 进入退出 + 数据完整性
└── 异常：各状态下的命令处理行为
```

---

## 6.2 性能测试

### 6.2.1 性能测试基本指标

| 指标 | 测试工具命令示例 (fio) |
|------|----------------------|
| 顺序读带宽 | `fio --bs=128k --rw=read --iodepth=32 --numjobs=1` |
| 顺序写带宽 | `fio --bs=128k --rw=write --iodepth=32 --numjobs=1` |
| 随机读 IOPS | `fio --bs=4k --rw=randread --iodepth=32 --numjobs=1` |
| 随机写 IOPS | `fio --bs=4k --rw=randwrite --iodepth=32 --numjobs=1` |
| 混合随机读写 | `fio --bs=4k --rw=randrw --rwmixread=70 --iodepth=32` |
| 延迟 (QD=1) | `fio --bs=4k --rw=randread --iodepth=1` |

### 6.2.2 性能测试方法论

#### Precondition（预处理）

```
性能测试前必须预处理设备到稳定状态：

1. Secure Erase（FOB 测试跳过此步）
2. 顺序写满全盘（至少 2 次）
3. 随机写 4K 至稳态（WAF 稳定、IOPS 变化 <5%）

预处理不足 → 测试结果偏高且不可重现
```

#### 稳态（Steady State）判定

根据 SNIA PTS（Performance Test Specification）：

```
滑动窗口法：
1. 每轮测试取一个数据点
2. 取最近 5 轮数据点
3. 如果 Max 和 Min 都在均值的 ±10% 以内 → 达到稳态

     Data Points
     │  *   *   *   *   *
     │    ╱─────────╲
     │   ╱   ±10%    ╲
     │──╱─────────────╲──
     │
     └──────────────────── Round
```

#### 性能测试类型

| 类型 | 描述 | 典型场景 |
|------|------|---------|
| **FOB (Fresh Out of Box)** | 出厂状态性能 | 产品宣传指标 |
| **Steady State** | 稳态性能 | 真实使用场景 |
| **Burst** | 短时间高负载 | 应用启动、文件拷贝 |
| **Degradation** | 性能衰减曲线 | 长期使用评估 |
| **Latency Percentile** | P50/P99/P999/P9999 | 延迟敏感应用 |
| **QD Sweep** | 不同队列深度性能 | 并发能力评估 |
| **Block Size Sweep** | 不同块大小性能 | 负载适配评估 |
| **Mixed Workload** | 读写混合 | 真实负载模拟 |

### 6.2.3 性能分析

```
性能瓶颈定位流程：

1. 排除主机侧瓶颈
   ├── CPU 利用率、中断亲和性
   ├── 驱动/OS 调度延迟
   └── PCIe/UFS 链路配置

2. 定位设备侧瓶颈
   ├── 前端（Host Interface）
   │   └── 命令解析、队列管理开销
   ├── 中端（FTL）
   │   └── 映射表查找、GC 触发
   └── 后端（Flash Channel）
       └── NAND 读写时间、通道利用率

3. 分析工具
   ├── fio latency log → 延迟分布
   ├── blktrace → IO 调度分析
   ├── Protocol Analyzer → 命令级时序
   └── FW 内部 trace → FTL/GC 事件
```

---

## 6.3 可靠性测试

### 6.3.1 掉电测试（Power Loss Protection）

**这是存储测试中最重要的测试之一。**

```
掉电测试基本流程：

循环 N 次 {
  1. 写入数据（记录 metadata：LBA, 数据, 写入时间）
  2. 随机时刻触发掉电
     ├── 写操作进行中掉电（最危险）
     ├── GC 进行中掉电
     ├── FW 映射表刷新中掉电
     └── Flush 命令后掉电
  3. 重新上电
  4. 验证：
     ├── 设备能正常初始化
     ├── 已确认写入的数据完整
     ├── 未确认写入的数据：要么完整要么不存在（原子性）
     └── 元数据一致性（SMART 计数器等）
}
```

#### 掉电方式

| 方式 | 实现 | 特点 |
|------|------|------|
| **Graceful Shutdown** | 发送 Shutdown 命令后断电 | 正常路径 |
| **Ungraceful (SPOR)** | 直接切断电源 | 突发掉电，最严格 |
| **Brown-out** | 电压缓慢下降 | 模拟电池耗尽 |
| **Power Glitch** | 短暂断电后恢复 | 电源不稳定 |

#### 掉电验证要点

| 验证项 | 方法 |
|--------|------|
| 数据原子性 | 检查部分写入是否以最小原子单位（通常 4KB）为边界 |
| 映射表一致性 | 写入数据能否正确读回（FTL L2P 恢复正确） |
| SMART 持久性 | 掉电前后 SMART 计数器不回退 |
| Boot Time | 掉电恢复后的启动时间不显著增加 |

### 6.3.2 耐久度测试（Endurance）

```
耐久度测试流程：

1. 初始化：记录初始 SMART 值（Write Count, Spare Blocks, Wear Level）
2. 持续写入负载：
   ├── 写入模式：随机 4K + 顺序 128K 混合
   ├── 写入量：目标 TBW / DWPD
   └── 定期检查点：
       ├── 数据正确性验证
       ├── SMART 值记录
       ├── 性能采样
       └── ECC 纠错统计
3. 持续直到：
   ├── 达到标称 TBW → 检查是否进入只读模式
   ├── UBER 超标 → 记录失效点
   └── 性能降级超过阈值

耐久度时间线：
|──── 初期 ────|──── 中期 ────|──── 末期 ────|
  性能稳定         WAF 上升        Spare Block 耗尽
  BER 低           BER 缓慢上升    BER 快速上升
  ECC 纠错少       ECC 纠错增多    LDPC 接近极限
```

### 6.3.3 温度测试

| 测试项 | 条件 | 验证 |
|--------|------|------|
| 高温功能 | 70°C - 85°C | 数据正确性 |
| 低温功能 | -20°C - -40°C | 启动 + 数据正确性 |
| 温度循环 | -40°C ↔ 85°C, 100+ cycles | 焊点/连接器可靠性 |
| Thermal Throttling | 持续满载至温度阈值 | 性能降级曲线 |

### 6.3.4 数据保持测试（Data Retention）

```
流程：
1. 写入数据 → 记录 NAND P/E cycles
2. 高温烘烤（85°C - 125°C 加速老化）
   ├── 消费级：40°C 保存, 1 年 → 等效烘烤条件
   └── 企业级：55°C 保存, 3 个月 → 等效烘烤条件
3. 降温后读取数据
4. 检查 BER 和数据正确性

加速因子：Arrhenius 模型
  AF = exp[Ea/k × (1/T_use - 1/T_test)]
```

---

## 6.4 合规测试

### 6.4.1 NVMe 合规测试

```
NVMe Compliance Test Suite:

├── 基本功能合规
│   ├── Controller Identify 字段检查
│   ├── Namespace Identify 字段检查
│   ├── Admin Command 响应正确性
│   └── IO Command 响应正确性
│
├── 错误处理合规
│   ├── 非法 Opcode → Status: Invalid Command Opcode
│   ├── 非法 Namespace → Status: Invalid Namespace
│   ├── 非法 LBA → Status: LBA Out of Range
│   └── 非法参数 → Status: Invalid Field
│
├── 电源管理合规
│   ├── Power State 转换时序
│   └── APST 行为
│
└── 互操作性（Interop）
    ├── 不同平台（Intel/AMD/ARM）
    ├── 不同驱动版本
    └── 不同 OS（Linux/Windows）
```

### 6.4.2 UFS 合规测试

```
UFS Compliance Test (JEDEC):

├── 协议层合规
│   ├── UniPro 链路训练
│   ├── Gear/Rate 协商
│   └── Power Mode 转换
│
├── 传输层合规
│   ├── UPIU 格式
│   ├── SCSI 命令响应
│   └── Task Management
│
├── 设备管理合规
│   ├── Descriptor 读写
│   ├── Attribute 读写
│   └── Flag 读写
│
└── 功能合规
    ├── RPMB 操作
    ├── Write Booster
    ├── HPB
    └── LU 管理
```

---

## 6.5 安全测试

| 测试项 | NVMe | UFS |
|--------|------|-----|
| 数据加密 | TCG Opal / eDrive | Inline Crypto Engine |
| 安全擦除 | Format NVM (Crypto Erase) | PURGE 操作 |
| 身份认证 | TCG Opal Admin/User | RPMB HMAC |
| 防重放 | — | RPMB Write Counter |
| 密钥管理 | Key per Range | Key per LU |

---

## 6.6 AI 在本章知识中的应用

### ✅ AI 能做的
- **性能回归检测**：时序异常检测模型自动发现性能回归（比人工盯数据高效）
- **掉电测试结果分析**：NLP 模型解析掉电后 dump 的 metadata，自动判断一致性
- **耐久度趋势预测**：回归模型基于 SMART 数据预测设备何时达到寿命终点
- **合规测试用例生成**：LLM 基于 Spec 文本生成合规测试检查项
- **Workload 模式识别**：聚类算法对真实应用 IO trace 做分类，指导测试负载设计

### ⚠️ AI 的局限性
- **掉电时序控制**：掉电时刻精度要求 μs 级，需要硬件掉电器，AI 无法替代
- **合规判定的确定性**：Spec 合规是二值判定（pass/fail），AI 概率判断不适用
- **物理可靠性测试**：温度循环、振动测试等需要实际物理环境，AI 无法模拟
- **安全测试的对抗性**：安全测试需要渗透测试思维，AI 生成的攻击向量覆盖面有限
- **数据保持的加速模型**：Arrhenius 模型的参数需要实验数据拟合，不能纯靠 AI 预测

---

## 本章练习

1. 设计一套完整的掉电测试方案，包括测试工具、掉电方式、验证点
2. 用 fio 编写一个性能测试脚本，覆盖顺序读写和随机读写的稳态测试
3. 为 NVMe Format NVM 命令设计一组合规测试用例（至少 10 条）
4. 解释 WAF 如何影响 SSD 耐久度，推导 WAF=2 时 TBW 的等效变化
5. 设计一个 RPMB 安全测试方案，覆盖正常流程和攻击场景
