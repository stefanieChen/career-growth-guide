# SSD/UFS 存储测试新人学习路线图

> 本系列面向即将进入 SSD/UFS 固件存储测试领域的新人，从理论到实战，逐步构建完整知识体系。
> 每个章节均会标注 **AI 可辅助的环节** 以及 **AI 的局限性**。

---

## 学习阶段总览

```
阶段一：理论基础（第 1-4 周）
  ├── 01 存储基础理论
  ├── 02 SSD 体系结构与协议
  ├── 03 UFS 体系结构与协议
  └── 04 嵌入式系统基础

阶段二：测试方法论（第 5-6 周）
  ├── 05 固件测试基础
  └── 06 存储专项测试方法

阶段三：工具与实战（第 7-8 周）
  ├── 07 测试工具与自动化
  └── 08 AI 在存储测试中的应用与局限
```

---

## 章节索引

| 编号 | 主题 | 文件 | 预计学习时间 |
|------|------|------|-------------|
| 01 | 存储基础理论（NAND Flash / FTL / ECC） | [01-storage-fundamentals.md](01-storage-fundamentals.md) | 5-7 天 |
| 02 | SSD 体系结构与协议（NVMe / SATA / PCIe） | [02-ssd-architecture.md](02-ssd-architecture.md) | 4-5 天 |
| 03 | UFS 体系结构与协议（JEDEC / SCSI / UniPro） | [03-ufs-architecture.md](03-ufs-architecture.md) | 4-5 天 |
| 04 | 嵌入式系统基础（MCU / RTOS / 固件概念） | [04-embedded-fundamentals.md](04-embedded-fundamentals.md) | 5-7 天 |
| 05 | 固件测试基础（测试分类 / 流程 / 缺陷管理） | [05-firmware-testing-fundamentals.md](05-firmware-testing-fundamentals.md) | 3-4 天 |
| 06 | 存储专项测试方法（性能 / 可靠性 / 合规） | [06-storage-test-methodology.md](06-storage-test-methodology.md) | 5-7 天 |
| 07 | 测试工具与自动化框架 | [07-test-tools-and-automation.md](07-test-tools-and-automation.md) | 5-7 天 |
| 08 | AI 在存储测试中的应用与局限 | [08-ai-in-storage-testing.md](08-ai-in-storage-testing.md) | 3-4 天 |

---

## 学习建议

1. **理论先行，实操跟进** — 每学完一个理论章节，尝试用实际设备或仿真环境验证
2. **协议规范随查随学** — NVMe Spec、UFS JEDEC Spec 是字典，不需要通读，遇到问题再查
3. **日志分析是核心技能** — 学会看 trace、decode command、分析 error log
4. **建立自己的知识笔记** — 将遇到的 bug pattern、测试 trick 持续积累

---

## 推荐参考资料

### 书籍
- 《深入浅出 SSD：固态存储核心技术、原理与实战》（SSD 入门经典）
- 《NVMe 技术详解》
- 《嵌入式系统设计与实践》（Elecia White）

### 规范文档
- **NVMe Specification** — https://nvmexpress.org/specifications/
- **JEDEC UFS Specification (JESD220)** — https://www.jedec.org/
- **JEDEC eMMC Specification (JESD84)** — 作为 UFS 前身的参考

### 在线资源
- **Linux kernel source** — NVMe / UFS driver 实现（drivers/nvme/, drivers/ufs/）
- **FIO documentation** — https://fio.readthedocs.io/
- **SPDK** — https://spdk.io/
