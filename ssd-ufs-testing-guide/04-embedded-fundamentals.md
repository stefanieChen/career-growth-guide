# 04 — 嵌入式系统基础

> SSD/UFS 的固件运行在嵌入式处理器上。理解嵌入式基础，才能读懂固件行为、定位底层 Bug。

---

## 4.1 嵌入式系统概述

### 什么是嵌入式系统
- 专用计算系统，嵌入在更大设备中，执行特定功能
- SSD Controller 内部就是一个典型嵌入式系统：ARM/RISC-V 核 + SRAM + 外设

### SSD/UFS Controller 内部架构（简化）

```
┌─────────────────────────────────────────────────────────┐
│                   SSD/UFS Controller SoC                 │
│                                                          │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌────────┐  │
│  │ CPU Core │  │ CPU Core │  │ Hardware  │  │ SRAM   │  │
│  │ (ARM     │  │ (ARM     │  │ Accelerator│ │ (TCM)  │  │
│  │ Cortex-R │  │ Cortex-R │  │ (ECC/DMA/ │  │        │  │
│  │ or M)    │  │ or M)    │  │  AES)     │  │        │  │
│  └──────────┘  └──────────┘  └──────────┘  └────────┘  │
│                                                          │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌────────┐  │
│  │ Host I/F │  │ Flash    │  │ DRAM     │  │ Debug  │  │
│  │ (NVMe/   │  │ Channel  │  │ Controller│ │ (JTAG/ │  │
│  │  UFS)    │  │ Controller│ │          │  │  SWD)  │  │
│  └──────────┘  └──────────┘  └──────────┘  └────────┘  │
└─────────────────────────────────────────────────────────┘
```

---

## 4.2 处理器基础

### 4.2.1 ARM Cortex 系列在存储中的应用

| 系列 | 定位 | 存储中的应用 |
|------|------|------------|
| Cortex-A | 应用处理器 | 高端企业级 SSD（运行 Linux） |
| Cortex-R | 实时处理器 | 主流 SSD/UFS Controller（确定性时延） |
| Cortex-M | 微控制器 | 低端/辅助处理器 |
| RISC-V | 开放架构 | 新一代存储 Controller（逐步增多） |

### 4.2.2 为什么 SSD 常用 Cortex-R

- **确定性中断响应**：实时性保证（μs 级）
- **紧耦合内存（TCM）**：SRAM 直接连接 CPU，零等待延迟
- **ECC on SRAM**：内存错误保护
- **无 MMU（或简化版）**：减少复杂度，但无虚拟内存

### 4.2.3 关键概念

- **中断（Interrupt）**：外设事件触发 CPU 跳转到中断处理函数（ISR）
  - NVMe Doorbell write → 触发 Host 命令到达中断
  - NAND 操作完成 → 触发 Flash done 中断
- **DMA（Direct Memory Access）**：数据搬运不经过 CPU，减轻 CPU 负载
- **MMIO（Memory-Mapped I/O）**：外设寄存器映射到内存地址空间

---

## 4.3 固件基础

### 4.3.1 Bare-metal vs RTOS

| 方式 | 描述 | SSD 中的使用 |
|------|------|-------------|
| **Bare-metal** | 无 OS，主循环 + 中断 | 简单控制器、辅助 CPU |
| **RTOS** | 实时操作系统，多任务调度 | 主流 SSD/UFS 固件 |

### 4.3.2 常见 RTOS

| RTOS | 特点 | 存储领域应用 |
|------|------|-------------|
| FreeRTOS | 开源、轻量 | 中低端 Controller |
| μC/OS | 商用、认证完善 | 汽车级 UFS |
| ThreadX (Azure RTOS) | 小足迹、安全认证 | 企业/汽车级 |
| 自研 RTOS | 高度定制 | 大厂 SSD Controller |

### 4.3.3 RTOS 核心概念

```
┌──────────────────────────────────────────┐
│               RTOS Scheduler             │
│                                          │
│  Task A (HIL)   ──────▶  优先级: 高      │
│  Task B (FTL)   ──────▶  优先级: 中      │
│  Task C (GC)    ──────▶  优先级: 低      │
│  Task D (BG)    ──────▶  优先级: 最低    │
│                                          │
│  ISR (中断) ──────────▶  最高优先级      │
└──────────────────────────────────────────┘
```

- **任务（Task/Thread）**：固件的执行单元，各有优先级
  - HIL Task：处理主机命令（最高优先级）
  - FTL Task：地址映射和数据搬运
  - GC Task：后台垃圾回收
  - BG Task：SMART 统计、温度监控等
- **信号量（Semaphore）/ 互斥锁（Mutex）**：任务间同步
- **消息队列（Message Queue）**：任务间通信
- **定时器（Timer）**：周期性事件触发

### 4.3.4 固件启动流程

```
1. 上电复位（Power-On Reset）
2. BootROM 执行（Controller 内置 ROM）
3. 加载 FW 到 SRAM/DRAM
   ├── 从 NAND 的 FW 存储区读取
   └── 或从 Boot LU 读取（UFS）
4. 硬件初始化
   ├── DRAM 训练
   ├── NAND 通道初始化
   └── Host 接口初始化
5. FTL 恢复
   ├── 加载 L2P 映射表
   ├── 扫描 Open Block 状态
   └── 掉电恢复（Power Loss Recovery）
6. 设备就绪（Ready for Host Commands）
```

**测试要点**：
- 启动时间（Boot Time）
- 异常掉电后的恢复正确性
- FW 损坏时的 fallback 机制

---

## 4.4 内存管理

### 4.4.1 SSD/UFS 中的内存类型

| 内存 | 大小 | 用途 | 特性 |
|------|------|------|------|
| **TCM (SRAM)** | 几十 KB - 几百 KB | FW 代码热路径、关键数据 | 最快、掉电丢失 |
| **内部 SRAM** | 几百 KB - 几 MB | 缓冲区、临时数据 | 快、掉电丢失 |
| **外部 DRAM** | 256MB - 4GB+ | L2P 映射表、读写缓存 | 大容量、掉电丢失 |
| **NAND** | 用户容量 | 数据持久化存储 | 持久、慢 |

### 4.4.2 DRAM-less 设计

- 低端 SSD/UFS 无外挂 DRAM
- L2P 映射表存在 NAND 中，按需缓存到 SRAM
- **HMB（Host Memory Buffer）**：NVMe 允许使用主机内存缓存映射表
- **HPB**：UFS 的类似机制

---

## 4.5 固件调试技术

### 4.5.1 JTAG / SWD

```
调试主机 ←── JTAG/SWD 探针 ──→ Controller CPU
  │
  ├── 单步执行
  ├── 设置断点
  ├── 读写寄存器和内存
  └── 下载/验证固件
```

- **JTAG**：标准调试接口，4/5 线
- **SWD（Serial Wire Debug）**：ARM 专用，2 线（更少引脚）
- **使用场景**：固件开发阶段、死机（crash）分析

### 4.5.2 UART / 串口日志

```
Controller UART TX ──→ 串口转 USB ──→ PC Terminal
                       (115200 baud)
```

- 固件运行时输出日志、错误信息
- 最基本但最常用的调试手段
- **测试工程师必备技能**：读懂 UART log

### 4.5.3 Trace / Event Log

- 固件内部记录关键事件到 NAND 或 SRAM 环形缓冲区
- 掉电后可通过特殊命令或 JTAG 提取
- 包含：命令时间戳、GC 事件、错误事件、异常复位原因

### 4.5.4 Protocol Analyzer

| 接口 | 分析仪类型 | 用途 |
|------|-----------|------|
| PCIe | PCIe Analyzer (Teledyne LeCroy, Keysight) | NVMe 命令 trace |
| UFS | UFS Analyzer (Keysight, Ellisys) | UPIU trace |
| NAND | Logic Analyzer + NAND decode | Flash 操作时序 |

---

## 4.6 嵌入式 C 语言要点

存储固件几乎全部用 C（少量汇编）编写，需要掌握：

### 4.6.1 关键语言特性

```c
// 1. volatile — 防止编译器优化掉硬件寄存器访问
volatile uint32_t *reg = (volatile uint32_t *)0x40001000;
*reg = 0x01;  // 必须每次真正写入

// 2. 位操作 — 寄存器字段操作
#define BIT(n) (1U << (n))
reg |= BIT(3);    // 置位第3位
reg &= ~BIT(3);   // 清除第3位

// 3. 结构体对齐 — 命令/数据结构与硬件对齐
typedef struct __attribute__((packed)) {
    uint8_t  opcode;
    uint8_t  flags;
    uint16_t tag;
    uint32_t lba;
    uint32_t length;
} nvme_cmd_t;

// 4. 内存屏障 — 保证操作顺序
__asm__ __volatile__("dmb" ::: "memory");
```

### 4.6.2 常见固件 Bug 类型

| Bug 类型 | 描述 | 检测方法 |
|---------|------|---------|
| 缓冲区溢出 | 写入超过分配大小 | 静态分析、边界测试 |
| 竞态条件 | 多任务/中断共享数据未保护 | 压力测试、代码审查 |
| 内存泄漏 | 分配未释放 | 长时间运行监控 |
| 未初始化变量 | 使用未赋值的变量 | 编译警告、静态分析 |
| 寄存器时序 | 写寄存器顺序错误 | 硬件仿真、波形分析 |
| 中断优先级反转 | 低优先级任务持有高优先级资源 | RTOS 分析工具 |

---

## 4.7 硬件仿真与验证

### 4.7.1 FPGA 原型验证

```
RTL 设计 ──编译──▶ FPGA Bitstream ──下载──▶ FPGA Board
                                              │
                                    运行固件 + 功能验证
```

- SSD Controller 在量产前会在 FPGA 上验证
- 频率通常只有实际芯片的 1/10 - 1/100
- 测试工程师可能需要在 FPGA 平台上做早期功能验证

### 4.7.2 仿真器（Emulator / Simulator）

- **指令级仿真**：QEMU 等，模拟 CPU 执行
- **系统级仿真**：包含外设模型（NAND 模型、Host 接口模型）
- **硬件仿真加速器**：Synopsys ZeBu, Cadence Palladium

---

## 4.8 AI 在本章知识中的应用

### ✅ AI 能做的
- **固件日志自动分析**：NLP/异常检测模型处理海量 UART/Trace log，自动提取异常模式
- **静态代码分析增强**：AI 辅助的代码扫描（如 CodeQL + ML 模型）检测复杂 Bug 模式
- **Crash Dump 自动分类**：对 crash 现场（寄存器、调用栈）做聚类，自动归因到已知 Bug
- **RTOS 调度分析**：ML 模型分析任务调度 trace，发现优先级反转或饥饿问题

### ⚠️ AI 的局限性
- **硬件调试不可替代**：JTAG 调试、信号完整性分析需要人工 + 仪器
- **嵌入式资源受限**：Controller 上跑不了复杂 ML 模型（SRAM/算力有限）
- **固件安全敏感**：存储固件涉及数据安全，AI 生成的代码需要严格审查
- **实时性约束**：固件关键路径的时间约束以 μs 计，AI 推理延迟不可接受
- **领域知识壁垒**：AI 对 NAND Flash 时序、Controller 寄存器语义缺乏深度理解

---

## 本章练习

1. 解释为什么 SSD Controller 使用 Cortex-R 而非 Cortex-A
2. 画出 SSD 固件从上电到接收第一条主机命令的完整启动流程
3. 列举 3 种 RTOS 中任务间同步的机制，并说明在 SSD 固件中的应用场景
4. 写一个 C 代码片段：定义一个 NVMe Submission Queue Entry 的结构体（参考 NVMe Spec）
5. 解释 volatile 关键字在嵌入式编程中的作用，举一个不使用 volatile 会出 Bug 的例子
