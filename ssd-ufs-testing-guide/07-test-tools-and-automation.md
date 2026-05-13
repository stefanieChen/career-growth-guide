# 07 — 测试工具与自动化

> 掌握工具是提升测试效率的关键。本章覆盖从命令行工具到自动化框架的完整工具链。

---

## 7.1 NVMe 测试工具

### 7.1.1 nvme-cli

Linux 下最常用的 NVMe 管理工具。

```bash
# 列出所有 NVMe 设备
nvme list

# 查看设备信息
nvme id-ctrl /dev/nvme0 -H        # Identify Controller（人类可读）
nvme id-ns /dev/nvme0n1 -H        # Identify Namespace

# SMART 信息
nvme smart-log /dev/nvme0

# 读写测试
nvme read /dev/nvme0n1 --start-block=0 --block-count=7 --data-size=4096 --data=read.bin
nvme write /dev/nvme0n1 --start-block=0 --block-count=7 --data-size=4096 --data=write.bin

# TRIM
nvme dsm /dev/nvme0n1 --ad --slbs=0 --blocks=1024

# 固件管理
nvme fw-download /dev/nvme0 --fw=firmware.bin
nvme fw-commit /dev/nvme0 --slot=1 --action=1

# Format
nvme format /dev/nvme0n1 --ses=1    # Crypto Erase

# Namespace 管理
nvme create-ns /dev/nvme0 --nsze=1048576 --ncap=1048576 --flbas=0 --dps=0
nvme attach-ns /dev/nvme0 --namespace-id=2 --controllers=0
nvme delete-ns /dev/nvme0 --namespace-id=2
```

### 7.1.2 SPDK（Storage Performance Development Kit）

```
用户态 NVMe 驱动，绕过内核，极致性能。

SPDK 架构：
┌─────────────────────────┐
│    SPDK Application     │
├─────────────────────────┤
│    SPDK NVMe Driver     │  ← 用户态，无内核开销
├─────────────────────────┤
│    DPDK / VFIO          │  ← 直接操作 PCIe BAR
└─────────────────────────┘

用途：
├── 性能极限测试（消除内核瓶颈）
├── 自定义命令序列（Vendor Specific）
├── NVMe-oF（NVMe over Fabrics）测试
└── 自动化测试框架的底层驱动
```

```bash
# SPDK perf 测试示例
spdk_nvme_perf -q 128 -o 4096 -w randread -t 60

# SPDK identify
spdk_nvme_identify -r trtype:PCIe traddr:0000:01:00.0
```

### 7.1.3 DNVMe / nvmetools

- **DNVMe**：开源 NVMe 合规测试框架（用户态直接操作寄存器）
- **nvmetools**：辅助工具集（日志解析、命令构造）

---

## 7.2 UFS 测试工具

### 7.2.1 Linux UFS 工具

```bash
# UFS 设备信息（通过 sysfs）
cat /sys/bus/platform/drivers/ufshcd/*/device_descriptor/*
cat /sys/bus/platform/drivers/ufshcd/*/health_descriptor/*
cat /sys/bus/platform/drivers/ufshcd/*/string_descriptors/*

# ufs-utils（开源 UFS 管理工具）
ufs-utils desc -a -p /dev/bsg/ufs-bsg0        # 读取所有 Descriptor
ufs-utils attr -a -p /dev/bsg/ufs-bsg0        # 读取所有 Attribute
ufs-utils flag -a -p /dev/bsg/ufs-bsg0        # 读取所有 Flag
ufs-utils uic -t 0 -p /dev/bsg/ufs-bsg0       # UniPro DME Get

# sg3_utils（SCSI 工具集，适用于 UFS）
sg_inq /dev/sda                                # INQUIRY
sg_readcap /dev/sda                            # READ CAPACITY
sg_read_buffer /dev/sda                        # READ BUFFER
sg_modes /dev/sda                              # MODE SENSE
sg_start /dev/sda --stop                       # START STOP UNIT
```

### 7.2.2 Android 平台 UFS 测试

```bash
# Android adb shell
adb shell cat /proc/scsi/scsi
adb shell cat /sys/devices/platform/*/host*/scsi_host/host*/unique_id
adb shell cat /sys/class/scsi_device/*/device/model

# UFS health
adb shell cat /sys/devices/platform/soc/*/health_descriptor/bPreEOLInfo
adb shell cat /sys/devices/platform/soc/*/health_descriptor/bDeviceLifeTimeEstA

# IO 性能（Android 上的 fio）
adb push fio /data/local/tmp/
adb shell /data/local/tmp/fio --filename=/data/test --bs=4k --rw=randread --iodepth=32 --runtime=30
```

---

## 7.3 通用 IO 测试工具

### 7.3.1 fio（Flexible I/O Tester）

```ini
; fio 配置文件示例：4K 随机读写混合稳态测试
[global]
ioengine=libaio
direct=1
group_reporting
time_based
runtime=300
ramp_time=60

[randmix]
filename=/dev/nvme0n1
bs=4k
rw=randrw
rwmixread=70
iodepth=32
numjobs=4
```

**fio 关键参数详解**：

| 参数 | 含义 | 常用值 |
|------|------|--------|
| `ioengine` | IO 引擎 | libaio (Linux AIO), io_uring, sync |
| `direct` | 绕过 OS 缓存 | 1 (必须！否则测的是缓存) |
| `bs` | 块大小 | 4k, 8k, 128k, 1m |
| `rw` | 读写模式 | read, write, randread, randwrite, randrw |
| `iodepth` | 队列深度 | 1, 4, 32, 128, 256 |
| `numjobs` | 并发作业数 | 1, 4, 8 |
| `runtime` | 运行时间 | 60-3600 秒 |
| `ramp_time` | 预热时间 | 30-120 秒 |
| `write_lat_log` | 延迟日志 | 用于 P99/P999 分析 |
| `log_avg_msec` | 日志采样间隔 | 1000 (1秒) |

**fio 输出解读**：

```
  read: IOPS=95.2k, BW=372MiB/s (390MB/s)
   clat (usec): min=28, max=15234, avg=334.12, stdev=147.53
    clat percentiles (usec):
     |  1.00th=[  117],  5.00th=[  161], 10.00th=[  186],
     | 50.00th=[  310], 90.00th=[  506], 95.00th=[  570],
     | 99.00th=[  750], 99.50th=[  848], 99.90th=[ 1352],
     | 99.95th=[ 1876], 99.99th=[ 4752]

关键指标：
├── IOPS: 95.2k → 每秒 IO 次数
├── BW: 372 MiB/s → 带宽
├── avg latency: 334 μs → 平均延迟
├── P99: 750 μs → 99% 请求在 750μs 内完成
└── P9999: 4752 μs → 尾延迟
```

### 7.3.2 blktrace / blkparse

```bash
# 采集 IO trace
blktrace -d /dev/nvme0n1 -o trace

# 解析 trace
blkparse -i trace -o trace.txt

# 可视化
btt -i trace.blktrace.0 -o analysis
```

### 7.3.3 dd（简单 IO）

```bash
# 顺序写测试
dd if=/dev/zero of=/dev/nvme0n1 bs=1M count=1024 oflag=direct

# 顺序读测试
dd if=/dev/nvme0n1 of=/dev/null bs=1M count=1024 iflag=direct
```

---

## 7.4 协议分析工具

### 7.4.1 PCIe/NVMe Analyzer

| 工具 | 厂商 | 功能 |
|------|------|------|
| Summit T516 | Teledyne LeCroy | PCIe Gen5 协议分析 |
| U4421A | Keysight | PCIe Gen4/5 协议分析 |
| Mercury T2 | Teledyne LeCroy | NVMe 专用分析 |

**使用场景**：
- 命令级时序分析（SQ→CQ 延迟）
- 链路训练问题排查
- 错误注入和错误恢复验证

### 7.4.2 UFS Protocol Analyzer

| 工具 | 厂商 | 功能 |
|------|------|------|
| E7515B | Keysight | UFS 4.0 协议分析 |
| EX350 | Ellisys | UniPro/M-PHY 分析 |
| UFS Exerciser | Prodigy | UFS 合规测试 |

---

## 7.5 掉电测试工具

### 7.5.1 硬件掉电器

```
Power Controller 架构：

PC (控制端)
  │  USB/Ethernet
  ▼
┌──────────────────┐
│ Power Controller │
│  ├── Relay 1     │──── DUT 电源
│  ├── Relay 2     │──── DUT 电源（备用）
│  ├── Timer       │──── μs 级精度
│  └── Script API  │──── Python/REST 控制
└──────────────────┘
```

- **Hot Plug Controller**：PCIe 热插拔模拟
- **Programmable Power Supply**：可编程电源（模拟 Brown-out）
- **自研掉电板**：基于继电器/MOSFET 的简易方案

### 7.5.2 掉电测试脚本框架（伪代码）

```python
import power_controller
import nvme_io

def power_loss_test(iterations=1000):
    """掉电测试基本框架"""
    pc = power_controller.connect("192.168.1.100")
    
    for i in range(iterations):
        # 1. 上电
        pc.power_on()
        wait_device_ready("/dev/nvme0n1")
        
        # 2. 验证上一轮数据（跳过第一轮）
        if i > 0:
            verify_data(metadata_log)
        
        # 3. 写入新数据，记录 metadata
        metadata_log = write_with_metadata(
            device="/dev/nvme0n1",
            pattern="random",
            lba_range=(0, MAX_LBA),
            block_size=4096
        )
        
        # 4. 随机延迟后掉电
        random_delay = random.uniform(0.001, 5.0)  # 1ms - 5s
        time.sleep(random_delay)
        pc.power_off()
        
        # 5. 等待断电完成
        time.sleep(2.0)
    
    # 最终验证
    pc.power_on()
    wait_device_ready("/dev/nvme0n1")
    verify_data(metadata_log)
```

---

## 7.6 测试自动化框架

### 7.6.1 框架架构

```
┌──────────────────────────────────────────────────────┐
│                  CI/CD (Jenkins / GitLab)             │
└────────────────────┬─────────────────────────────────┘
                     │
┌────────────────────▼─────────────────────────────────┐
│              Test Orchestrator (Python)               │
│  ┌──────────┐ ┌──────────┐ ┌──────────────────────┐  │
│  │ Test     │ │ Config   │ │ Report Generator     │  │
│  │ Runner   │ │ Manager  │ │ (HTML/JSON/CSV)      │  │
│  └──────────┘ └──────────┘ └──────────────────────┘  │
└────────────────────┬─────────────────────────────────┘
                     │
┌────────────────────▼─────────────────────────────────┐
│              Test Libraries                           │
│  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌────────┐  │
│  │ NVMe Lib │ │ UFS Lib  │ │ IO Lib   │ │ Power  │  │
│  │ (nvme-cli│ │ (ufs-    │ │ (fio     │ │ Ctrl   │  │
│  │  / SPDK) │ │  utils)  │ │  wrapper)│ │ Lib    │  │
│  └──────────┘ └──────────┘ └──────────┘ └────────┘  │
└────────────────────┬─────────────────────────────────┘
                     │
              ┌──────┴──────┐
              │   DUT       │
              │ (SSD / UFS) │
              └─────────────┘
```

### 7.6.2 pytest 测试用例示例

```python
import pytest
import subprocess
import json


class TestNVMeBasic:
    """NVMe 基本功能测试集"""

    @pytest.fixture(autouse=True)
    def setup(self):
        """测试前准备"""
        self.device = "/dev/nvme0"
        self.namespace = "/dev/nvme0n1"

    def test_identify_controller(self):
        """验证 Identify Controller 返回正确"""
        result = subprocess.run(
            ["nvme", "id-ctrl", self.device, "-o", "json"],
            capture_output=True, text=True
        )
        assert result.returncode == 0
        data = json.loads(result.stdout)
        assert data["vid"] != 0, "Vendor ID should not be zero"
        assert len(data["sn"].strip()) > 0, "Serial number should not be empty"
        assert len(data["mn"].strip()) > 0, "Model number should not be empty"

    def test_smart_log(self):
        """验证 SMART 日志基本字段"""
        result = subprocess.run(
            ["nvme", "smart-log", self.device, "-o", "json"],
            capture_output=True, text=True
        )
        assert result.returncode == 0
        data = json.loads(result.stdout)
        assert data["critical_warning"] == 0, "No critical warnings expected"
        assert 0 < data["temperature"] < 100, "Temperature out of range"

    @pytest.mark.parametrize("bs,count", [
        (512, 1),
        (4096, 1),
        (4096, 256),
        (131072, 8),
    ])
    def test_write_read_verify(self, bs, count, tmp_path):
        """写入-读回-验证数据正确性"""
        write_file = tmp_path / "write.bin"
        read_file = tmp_path / "read.bin"
        total_size = bs * count

        # 生成随机数据
        subprocess.run(
            ["dd", "if=/dev/urandom", f"of={write_file}",
             f"bs={total_size}", "count=1"],
            check=True, capture_output=True
        )

        # 写入设备
        subprocess.run(
            ["nvme", "write", self.namespace,
             "--start-block=0", f"--block-count={count-1}",
             f"--data-size={total_size}", f"--data={write_file}"],
            check=True, capture_output=True
        )

        # 读回数据
        subprocess.run(
            ["nvme", "read", self.namespace,
             "--start-block=0", f"--block-count={count-1}",
             f"--data-size={total_size}", f"--data={read_file}"],
            check=True, capture_output=True
        )

        # 比较
        assert write_file.read_bytes() == read_file.read_bytes(), \
            f"Data mismatch at bs={bs}, count={count}"
```

### 7.6.3 测试报告模板

```
===========================================
 SSD Firmware Test Report
===========================================
FW Version:    v2.1.0-rc3
NAND Type:     TLC 176L
Controller:    XYZ-2000
Test Date:     2026-05-13
Tester:        Auto (Jenkins #1234)

-------------------------------------------
 Test Summary
-------------------------------------------
Total Cases:   450
Passed:        443  (98.4%)
Failed:        5    (1.1%)
Blocked:       2    (0.4%)

-------------------------------------------
 Failed Cases
-------------------------------------------
1. [P1] test_trim_large_range
   Error: TRIM 超过 256MB 范围时返回 Internal Error
   Log: /logs/trim_fail_20260513.log

2. [P2] test_power_state_ps3_to_ps0
   Error: PS3→PS0 退出延迟 15ms，超出声明值 10ms
   ...

-------------------------------------------
 Performance Summary
-------------------------------------------
                     Target    Actual    Status
Seq Read (128K):     3500 MB/s 3520 MB/s  PASS
Seq Write (128K):    3000 MB/s 3010 MB/s  PASS
Rand Read 4K QD32:   800K IOPS 795K IOPS  PASS
Rand Write 4K QD32:  500K IOPS 480K IOPS  WARN (-4%)
```

---

## 7.7 持续集成（CI）

```yaml
# Jenkins Pipeline 示例 (Jenkinsfile)
pipeline {
    agent { label 'ssd-test-bench' }

    stages {
        stage('Prepare') {
            steps {
                sh 'nvme format /dev/nvme0n1 --ses=0'
                sh 'sleep 5'
            }
        }

        stage('Smoke Test') {
            steps {
                sh 'pytest tests/smoke/ -v --junitxml=smoke_results.xml'
            }
        }

        stage('Functional Test') {
            steps {
                sh 'pytest tests/functional/ -v --junitxml=func_results.xml -x'
            }
        }

        stage('Performance Test') {
            steps {
                sh 'python scripts/perf_test.py --config perf_config.yaml'
            }
        }

        stage('Report') {
            steps {
                junit '*_results.xml'
                archiveArtifacts 'logs/**'
            }
        }
    }

    post {
        failure {
            emailext subject: "SSD Test FAILED - Build ${BUILD_NUMBER}",
                     body: "Check ${BUILD_URL} for details",
                     to: "team@example.com"
        }
    }
}
```

---

## 7.8 AI 在本章知识中的应用

### ✅ AI 能做的
- **测试脚本自动生成**：LLM 基于自然语言描述生成 fio 配置和 pytest 用例
- **测试结果智能分析**：ML 对历史测试结果做趋势分析，自动标记回归
- **日志根因分析**：NLP 模型从海量 UART/trace log 中提取关键错误链
- **Flaky Test 检测**：统计模型识别不稳定测试用例
- **测试报告自动摘要**：LLM 从详细报告中提取关键信息生成 executive summary
- **自动化脚本调试**：AI Copilot 辅助编写和调试测试自动化代码

### ⚠️ AI 的局限性
- **工具安装配置**：nvme-cli/SPDK 的编译安装、环境配置需要人工处理
- **硬件交互**：协议分析仪操作、掉电器接线等物理操作 AI 无法执行
- **性能调优**：fio 参数调优需要理解 IO 栈各层行为，AI 建议需验证
- **CI 环境维护**：Jenkins agent、硬件 node 管理是运维工作，不适合 AI 自动化
- **安全风险**：AI 生成的脚本直接操作存储设备，可能导致数据丢失，需人工审核

---

## 本章练习

1. 安装 nvme-cli，执行 Identify Controller 和 SMART Log，解读输出中的关键字段
2. 编写一个 fio 配置文件，测试 4K 随机写的 QD=1 到 QD=256 的 IOPS 变化曲线
3. 用 pytest 编写 5 个 NVMe 功能测试用例（Identify, Read, Write, TRIM, Flush）
4. 设计一个 Jenkins Pipeline，包含 Smoke → Functional → Performance → Report 阶段
5. 编写一个 Python 脚本，解析 fio JSON 输出并生成性能对比表
