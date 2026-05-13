# 03 — UFS 体系结构与协议

> UFS（Universal Flash Storage）是移动设备和汽车电子的主流嵌入式存储方案。
> 本章聚焦 UFS 与 SSD 的差异、UniPro/M-PHY 协议栈、以及 UFS 特有的测试要点。

---

## 3.1 UFS 在存储生态中的位置

```
嵌入式存储演进：
eMMC (JEDEC JESD84) ──▶ UFS (JEDEC JESD220) ──▶ UFS 4.0+

               eMMC                    UFS
接口           并行 8-bit bus          串行差分（M-PHY）
传输模式       半双工                  全双工
带宽           ~400 MB/s              UFS 3.1: ~2.3 GB/s
                                      UFS 4.0: ~4.6 GB/s
命令队列       无                      支持（MCQ / CQHCI）
电压           3.3V / 1.8V            1.2V（更低功耗）
```

---

## 3.2 UFS 系统架构

```
┌──────────────────────────────────────────────────────┐
│                Application Processor (AP)             │
│         (Application Layer / UFS Driver / SCSI)       │
└────────────────────┬─────────────────────────────────┘
                     │  UIC (UFS Interconnect)
┌────────────────────▼─────────────────────────────────┐
│              UFS Host Controller (UFSHCI)             │
│  ┌────────────────────────────────────────────────┐  │
│  │  UTP (UFS Transport Protocol)                  │  │
│  │  ── SCSI Command / Task Management / Query ──  │  │
│  ├────────────────────────────────────────────────┤  │
│  │  UniPro (Unified Protocol)                     │  │
│  │  ── Transport / Network / Data Link Layer ──   │  │
│  ├────────────────────────────────────────────────┤  │
│  │  M-PHY (MIPI Physical Layer)                   │  │
│  │  ── HS-Gear / PWM-Gear / Line Reset ──        │  │
│  └────────────────────────────────────────────────┘  │
└────────────────────┬─────────────────────────────────┘
                     │  2 lanes (Tx + Rx)
┌────────────────────▼─────────────────────────────────┐
│                 UFS Device                            │
│  ┌──────────┐ ┌──────────┐ ┌───────────────────────┐ │
│  │ Device   │ │ UFS      │ │ NAND Flash            │ │
│  │ Manager  │ │ FTL      │ │ (多 LU 映射)          │ │
│  └──────────┘ └──────────┘ └───────────────────────┘ │
│  ┌──────────┐ ┌──────────┐ ┌───────────────────────┐ │
│  │ RPMB     │ │ Boot LU  │ │ Well Known LU         │ │
│  └──────────┘ └──────────┘ └───────────────────────┘ │
└──────────────────────────────────────────────────────┘
```

---

## 3.3 UFS 协议栈详解

### 3.3.1 M-PHY（物理层）

| Gear 模式 | 方向 | 速率 (per lane) | 编码 |
|-----------|------|-----------------|------|
| PWM-G1~G7 | 低速 | 3 ~ 384 Mbps | NRZ |
| HS-G1 | 高速 | 1.5 Gbps | 8b10b |
| HS-G2 | 高速 | 2.9 Gbps | 8b10b |
| HS-G3 | 高速 | 5.8 Gbps | 8b10b |
| HS-G4 | 高速 | 11.6 Gbps | 128b/132b |
| HS-G5 | 高速 | 23.2 Gbps | 128b/132b |

- **Rate A / Rate B**：不同的时钟频率系列
- **1 Lane / 2 Lanes**：UFS 支持 1-2 lane 配置
- **测试要点**：Gear 切换时的稳定性、眼图质量、抖动（Jitter）

### 3.3.2 UniPro（统一协议层）

```
UniPro 分层：
┌──────────────────────┐
│ L4: Transport Layer  │  ── T_PDU, 端到端可靠传输
├──────────────────────┤
│ L3: Network Layer    │  ── Device ID 路由
├──────────────────────┤
│ L2: Data Link Layer  │  ── AFC (自适应流控), CRC
├──────────────────────┤
│ L1.5: PHY Adapter    │  ── Lane 管理, Power Mode
├──────────────────────┤
│ L1: M-PHY            │  ── 物理传输
└──────────────────────┘
```

- **DME (Device Management Entity)**：统一管理接口，用于配置各层参数
- **Power Mode Change**：Fast/Slow Auto/Manual 模式切换
- **Hibernate**：链路级低功耗状态
- **测试要点**：链路训练、错误恢复、Hibernate 进入/退出

### 3.3.3 UTP（UFS Transport Protocol）

UTP 定义了三种传输类型：

| 传输类型 | 用途 | 示例 |
|---------|------|------|
| **UPIU Command** | SCSI 命令传输 | Read/Write/UNMAP |
| **UPIU Task Management** | 任务管理 | Abort Task, LU Reset |
| **UPIU Query** | 设备管理查询 | Read/Write Descriptor/Attribute/Flag |

#### UPIU 结构（UFS Protocol Information Unit）

```
┌────────────────────────────────┐
│ UPIU Header (12 bytes)         │
│  - Transaction Type            │
│  - Flags / LUN                 │
│  - Task Tag                    │
│  - Command Set Type            │
│  - Data Segment Length         │
├────────────────────────────────┤
│ UPIU Payload                   │
│  - SCSI CDB / Response Data   │
│  - Query Request/Response      │
└────────────────────────────────┘
```

---

## 3.4 UFS SCSI 命令集

UFS 使用 SCSI 命令集（SPC/SBC）与设备交互：

### 常用 SCSI 命令

| 命令 | Opcode | 用途 | 测试重点 |
|------|--------|------|---------|
| TEST UNIT READY | 0x00 | 检查设备就绪 | 初始化后状态 |
| READ (10/16) | 0x28/0x88 | 读数据 | 数据正确性 |
| WRITE (10/16) | 0x2A/0x8A | 写数据 | 数据正确性 |
| UNMAP | 0x42 | TRIM/释放块 | GC 触发 |
| SYNCHRONIZE CACHE | 0x35 | 刷缓存 | 掉电前同步 |
| REQUEST SENSE | 0x03 | 查询错误信息 | 错误码正确性 |
| INQUIRY | 0x12 | 查询设备信息 | 字段准确性 |
| MODE SENSE/SELECT | 0x1A/0x15 | 查询/设置模式页 | 参数持久化 |
| START STOP UNIT | 0x1B | 启停 LU | 电源管理 |
| SECURITY PROTOCOL | 0xA2/0xB5 | RPMB 操作 | 安全功能 |
| FORMAT UNIT | 0x04 | 格式化 LU | 数据擦除 |

---

## 3.5 UFS 设备管理

### 3.5.1 Descriptor（描述符）

| Descriptor | IDN | 内容 | 测试要点 |
|-----------|-----|------|---------|
| Device | 0x00 | 设备基本信息 | 字段准确性 |
| Configuration | 0x01 | LU 配置 | 配置变更后生效 |
| Unit | 0x02 | 单个 LU 信息 | 各 LU 独立性 |
| Interconnect | 0x04 | UniPro 版本 | 版本匹配 |
| String | 0x05 | 厂商/产品名 | 编码正确 |
| Geometry | 0x07 | 容量/对齐参数 | 配置约束 |
| Power | 0x08 | 功耗参数 | 低功耗场景 |
| Health | 0x09 | 健康信息 | 寿命/坏块 |

### 3.5.2 Attribute（属性）

| Attribute | IDN | 内容 |
|-----------|-----|------|
| bBootLunEn | 0x00 | Boot LU 使能 |
| bCurrentPowerMode | 0x02 | 当前功耗模式 |
| bActiveICCLevel | 0x03 | 活跃电流等级 |
| bRefClkFreq | 0x0A | 参考时钟频率 |
| bConfigDescrLock | 0x14 | 配置锁定 |
| dDynCapNeeded | 0x1E | 动态容量需求 |

### 3.5.3 Flag（标志）

| Flag | IDN | 含义 |
|------|-----|------|
| fDeviceInit | 0x01 | 设备初始化完成 |
| fPermanentWPEn | 0x02 | 永久写保护 |
| fPowerOnWPEn | 0x03 | 上电写保护 |
| fBackgroundOpsEn | 0x04 | 后台操作使能 |
| fPurgeEnable | 0x06 | 清除使能 |

---

## 3.6 UFS 特有功能

### 3.6.1 Logical Unit (LU)

```
UFS Device
├── LU 0  (User Data, 128GB)     ← 用户数据主分区
├── LU 1  (User Data, 可选)
├── Boot LU A                     ← 存放 bootloader
├── Boot LU B                     ← 备份 bootloader
├── RPMB LU                       ← 安全存储（防重放）
└── Well Known LU
    ├── W-LU: Device              ← 设备级管理
    ├── W-LU: Boot                ← Boot 管理
    └── W-LU: RPMB               ← RPMB 管理
```

### 3.6.2 RPMB（Replay Protected Memory Block）

- **用途**：防重放攻击的安全存储区域（存 DRM 密钥、计数器等）
- **机制**：HMAC-SHA256 认证 + 写计数器（单调递增）
- **测试要点**：
  - 写计数器不可回滚
  - HMAC 验证失败时拒绝操作
  - 掉电后计数器持久性

### 3.6.3 Write Booster

- 用部分 SLC 缓存加速 TLC/QLC 写入
- **Dedicated mode**：固定 SLC 区域
- **Shared mode**：动态共享用户容量
- **测试要点**：Buffer 满后的性能跌落、Buffer 回刷正确性

### 3.6.4 HPB（Host Performance Booster）

- 主机端缓存 L2P 映射表，减少设备端映射表查找
- HPB Region / Sub-Region 管理
- **测试要点**：L2P 缓存命中率、脏映射更新

### 3.6.5 Turbo Write / Performance Throttling

- 温度/功耗保护机制
- 不同厂商实现差异大
- **测试要点**：throttle 阈值、恢复行为、性能降级曲线

---

## 3.7 UFS 版本对比

| 特性 | UFS 2.1 | UFS 3.1 | UFS 4.0 |
|------|---------|---------|---------|
| M-PHY Gear | HS-G3 | HS-G4 | HS-G5 |
| 单 Lane 带宽 | 600 MB/s | 1.2 GB/s | 2.3 GB/s |
| 2 Lane 带宽 | 1.2 GB/s | 2.4 GB/s | 4.6 GB/s |
| Write Booster | ✗ | ✓ | ✓ |
| HPB | ✗ | ✓ (HPB 2.0) | ✓ (HPB 3.0) |
| DeepSleep | ✗ | ✓ | ✓ |
| MCQ | ✗ | ✗ | ✓ |
| JEDEC Spec | JESD220C | JESD220F | JESD220G |

---

## 3.8 UFS vs NVMe SSD 测试差异

| 维度 | NVMe SSD | UFS |
|------|----------|-----|
| **接口** | PCIe (x1-x16) | M-PHY (1-2 lanes) |
| **命令集** | NVMe Command Set | SCSI (SPC/SBC) |
| **队列** | 多队列 (65K SQ) | 传统单队列 / MCQ (UFS 4.0) |
| **功耗管理** | PCIe ASPM + NVMe PS | UniPro Hibernate + UFS Power Mode |
| **安全** | TCG Opal / eDrive | RPMB + Inline Crypto |
| **形态** | M.2 / U.2 / EDSFF | BGA 封装（焊接在 PCB 上）|
| **测试环境** | PC/Server + PCIe slot | 手机/开发板 + 调试探针 |
| **调试手段** | PCIe Analyzer | UFS Protocol Analyzer + JTAG |

---

## 3.9 AI 在本章知识中的应用

### ✅ AI 能做的
- **UFS 协议日志自动分类**：NLP 对大量 UPIU trace 做异常检测和模式分类
- **Gear/Power Mode 切换测试用例生成**：组合爆炸问题，AI 可用搜索算法/遗传算法生成高覆盖组合
- **Write Booster 性能建模**：用 ML 对 SLC 缓存命中率和 TLC 回刷速率建模，预测不同负载下的性能
- **RPMB 安全测试辅助**：AI 辅助生成边界条件（如极端计数器值、畸形 HMAC 输入）

### ⚠️ AI 的局限性
- **M-PHY 信号完整性**：眼图分析、抖动测量依赖专业仪器，AI 在物理层测量中作用有限
- **JEDEC 合规测试**：合规测试有严格的 pass/fail 标准，不能用概率模型做判定
- **厂商私有特性**：各 UFS 厂商的 vendor-specific 命令和行为差异大，公开训练数据极少
- **嵌入式环境限制**：手机/SoC 平台上部署 AI 模型的资源开销需考虑

---

## 本章练习

1. 画出一条 UFS Read 命令从 AP 到 NAND 的完整数据路径，标注每一层的协议单元
2. 比较 NVMe 的 Namespace 和 UFS 的 Logical Unit，列出异同
3. 解释 RPMB 如何防止重放攻击，画出一次 RPMB 写操作的消息流
4. UFS 4.0 引入了 MCQ，解释它相比传统 UFSHCI 的优势
5. 查阅 UFS Health Descriptor，列出其中与设备寿命相关的字段
