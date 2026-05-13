# 第七篇：12 周学习计划

> 面向有 Python 基础和服务端测试经验的工程师，系统性地从零掌握 APP/WEB 自动化测试。

---

## 1. 学习路线总览

```
第 1~2 周    理论基础 + 环境搭建
第 3~4 周    Web 自动化（Selenium）
第 5~6 周    Web 自动化（Playwright）+ POM
第 7~8 周    APP 自动化（Appium）
第 9~10 周   框架工程化 + CI/CD
第 11 周     进阶实战
第 12 周     AI 赋能测试 + 综合项目
```

---

## 2. 分周详细计划

### 第 1 周：理论基础

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [01-theory.md](./01-theory.md)，理解测试金字塔 | 笔记：画出你所在项目的测试金字塔现状 |
| 周二 | 理解 Web 测试 vs APP 测试的差异 | 整理一份对比表 |
| 周三 | 学习 HTML/CSS/DOM 基础（如已掌握可跳过） | 能用 DevTools 查看和定位页面元素 |
| 周四 | 学习 Chrome DevTools 使用 | 掌握 Elements、Console、Network 三个面板 |
| 周五 | 分析现有项目，识别适合自动化的场景 | 输出：5~10 个适合自动化的用例清单 |

**本周目标**：理解自动化测试的定位和价值，能判断哪些场景适合自动化。

### 第 2 周：环境搭建

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 安装 Python 虚拟环境 + Selenium + ChromeDriver | 能用 `python -c "from selenium import webdriver; print('OK')"` 验证 |
| 周二 | 安装 Playwright + 浏览器 | 能用 `playwright codegen` 录制操作 |
| 周三 | 安装 Node.js + Appium 2.x + UiAutomator2 | `appium-doctor --android` 全部通过 |
| 周四 | 安装 Android Studio + 创建 AVD 模拟器 | 模拟器能正常启动，adb devices 可见 |
| 周五 | 安装 pytest + Allure + 其他依赖 | 创建项目骨架（参考 04-frameworks.md 项目结构） |

**本周目标**：所有工具环境就绪，能跑通每个工具的 Hello World。

### 第 3 周：Selenium 基础

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [02-web-tools.md](./02-web-tools.md) Selenium 部分 | 运行百度搜索示例 |
| 周二 | 元素定位练习：ID, CSS, XPath | 用 3 种方式定位同一元素 |
| 周三 | 等待机制：显式等待、隐式等待 | 改造百度搜索示例，全部使用显式等待 |
| 周四 | 表单操作：输入、下拉框、复选框、单选框 | 完成一个完整的表单填写脚本 |
| 周五 | iframe、多窗口、弹窗处理 | 在 the-internet.herokuapp.com 上练习 |

**本周目标**：掌握 Selenium 基本操作，能独立编写简单测试脚本。

**练习网站**：
- https://the-internet.herokuapp.com （各种 Web 场景练习）
- https://www.baidu.com
- https://sahitest.com/demo/

### 第 4 周：Selenium 进阶

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | Chrome Options 配置：无头模式、代理、禁用图片 | 配置文件管理不同环境 |
| 周二 | JavaScript 执行：滚动、隐藏元素操作 | 处理懒加载页面 |
| 周三 | 截图与录屏 | 封装截图工具函数 |
| 周四 | 异常处理与重试机制 | 封装带重试的 click/input 方法 |
| 周五 | **小项目**：完成一个完整的登录 + 搜索 + 结果验证流程 | 包含等待、断言、截图的完整脚本 |

**本周目标**：能处理常见的复杂场景，代码具备基本的健壮性。

### 第 5 周：Playwright 基础与对比

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [02-web-tools.md](./02-web-tools.md) Playwright 部分 | 运行 Playwright 版百度搜索 |
| 周二 | Playwright Locator API（get_by_text, get_by_role 等） | 对比 Selenium 定位方式 |
| 周三 | Playwright 特色：Codegen、Trace Viewer | 用 codegen 录制一个流程并完善 |
| 周四 | BrowserContext、存储状态、网络拦截 | 实现"登录态复用"（storage_state） |
| 周五 | **对比练习**：同一场景分别用 Selenium 和 Playwright 实现 | 输出对比报告：代码量、稳定性、速度 |

**本周目标**：掌握 Playwright 核心用法，能根据场景选择合适的工具。

### 第 6 周：Page Object Model

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [04-frameworks.md](./04-frameworks.md) POM 部分 | 理解 BasePage 设计 |
| 周二 | 实现 BasePage 基类 | 包含 find/click/input_text/get_text/screenshot |
| 周三 | 实现 2~3 个 Page 类（LoginPage, HomePage, SearchPage） | 定位器集中管理 |
| 周四 | 用 pytest Fixture 组装 Page 对象 | conftest.py 配置完成 |
| 周五 | 重构第 4 周的脚本为 POM 架构 | 完整的 POM 项目 |

**本周目标**：掌握 POM 模式，能构建可维护的测试项目。

### 第 7 周：Appium Android 基础

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [03-app-tools.md](./03-app-tools.md) | 理解 Appium 架构 |
| 周二 | Appium Inspector 使用：连接模拟器、查看元素 | 能用 Inspector 定位 3 个 APP 的元素 |
| 周三 | 编写第一个 APP 测试（计算器/设置） | 完成加法运算测试 |
| 周四 | 元素定位深入：ID、Accessibility ID、UIAutomator | 用不同方式定位同一元素 |
| 周五 | 手势操作：滑动、长按 | 实现列表滑动 + 长按删除 |

**本周目标**：能独立编写 Android APP 自动化测试。

### 第 8 周：Appium 进阶

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | APP 生命周期操作：安装/卸载/后台切换 | 测试 APP 后台恢复 |
| 周二 | 权限弹窗处理、Toast 验证、通知栏 | 封装通用的弹窗处理方法 |
| 周三 | WebView 混合应用测试 | 切换 Native ↔ WebView 上下文 |
| 周四 | APP 端 POM 封装 | 完成 2~3 个 APP Page 类 |
| 周五 | **小项目**：完成一个 APP 完整流程测试（登录→核心功能→退出） | 使用 POM + pytest |

**本周目标**：能处理 APP 测试中的各种复杂场景。

### 第 9 周：数据驱动 + 测试报告

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | pytest 参数化 + CSV/YAML 数据驱动 | 登录场景 10 组数据驱动 |
| 周二 | pytest Mark：smoke/regression/自定义标记 | 能按标记筛选运行 |
| 周三 | Allure 报告：装饰器、Step、附件 | 生成包含截图的 Allure 报告 |
| 周四 | 失败自动截图 + 日志集成 | conftest.py 中实现 hook |
| 周五 | pytest-xdist 并行执行 + pytest-rerunfailures 重试 | 对比串行 vs 4 并行的执行时间 |

**本周目标**：测试项目具备完整的数据驱动、报告、日志能力。

### 第 10 周：CI/CD 集成

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [05-ci-cd.md](./05-ci-cd.md) | 理解 CI/CD 中自动化测试的定位 |
| 周二 | GitHub Actions：配置 Web 测试 Workflow | Push 后自动运行冒烟测试 |
| 周三 | Docker 基础 + Selenium Grid（docker-compose） | 本地 Grid 跑通 |
| 周四 | 将测试接入 Selenium Grid | 远程执行 Chrome + Firefox 测试 |
| 周五 | 测试结果通知（钉钉/飞书/邮件） | 失败自动发通知 |

**本周目标**：测试能在 CI/CD 流水线中自动运行。

### 第 11 周：进阶技术

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [06-advanced.md](./06-advanced.md) | 了解进阶技术全景 |
| 周二 | 视觉回归测试（Playwright 截图对比） | 3 个页面的视觉回归用例 |
| 周三 | API + UI 混合策略 | 重构登录流程：API 登录 + UI 验证 |
| 周四 | Mock/Stub（Playwright route） | Mock 一个 API 并验证前端展示 |
| 周五 | 性能采集（Playwright Performance API） | 采集 3 个页面的加载性能指标 |

**本周目标**：掌握进阶测试技术，提升测试效率和覆盖度。

### 第 12 周：AI 赋能测试 + 综合项目

| 天 | 内容 | 交付物 |
|----|------|--------|
| 周一 | 阅读 [06b-ai-testing.md](./06b-ai-testing.md)，了解 AI 测试全景 | 整理 AI 可落地的场景清单 |
| 周二 | LLM 辅助用例生成：用 GPT/Ollama 从需求生成测试代码 | 对比 AI 生成 vs 手写用例 |
| 周三 | 实现自愈定位器 SmartLocator + LLM 失败分析 | 能自动重试备选定位 + 分析失败日志 |
| 周四 | **综合项目**：搭建完整自动化测试项目（见下方要求） | 含 POM + 数据驱动 + CI/CD + AI 辅助 |
| 周五 | 综合项目完善 + 总结分享 | 输出学习总结 PPT 或文档 |

#### 综合项目要求

完成一个包含以下要素的自动化测试项目：

- [ ] **POM 架构**：至少 5 个 Page 类
- [ ] **Web 测试**：至少 10 个 Web UI 用例
- [ ] **APP 测试**：至少 5 个 APP 用例（可选）
- [ ] **数据驱动**：至少 1 个场景使用 YAML/CSV 数据驱动
- [ ] **Allure 报告**：完整的 epic/feature/story/step 标注
- [ ] **失败截图**：自动捕获并附加到报告
- [ ] **CI/CD**：GitHub Actions 自动运行
- [ ] **并行执行**：pytest-xdist 支持
- [ ] **AI 辅助**：至少使用 1 项 AI 能力（用例生成 / 自愈定位 / 失败分析）
- [ ] **README**：项目说明、运行方式、架构说明

---

## 3. 推荐学习资源

### 书籍

| 书名 | 语言 | 推荐理由 |
|------|------|---------|
| 《Selenium 实战宝典》 | 中文 | Selenium Python 实战入门 |
| 《Test Automation with Python》 | 英文 | pytest + Selenium 最佳实践 |
| 《Appium Essentials》 | 英文 | Appium 系统入门 |
| 《Python 测试驱动开发》 | 中文 | TDD 思想 + 自动化测试 |

### 在线课程

| 平台 | 课程 | 说明 |
|------|------|------|
| **Selenium 官方文档** | https://www.selenium.dev/documentation/ | 最权威的参考 |
| **Playwright 官方文档** | https://playwright.dev/python/docs/intro | 入门首选，质量极高 |
| **Appium 官方文档** | https://appium.io/docs/en/latest/ | Appium 2.x 官方指南 |
| **pytest 官方文档** | https://docs.pytest.org/ | Fixture/参数化/插件 |
| **Real Python** | https://realpython.com | Python 测试相关高质量教程 |

### 练习网站

| 网站 | 用途 |
|------|------|
| https://the-internet.herokuapp.com | Web 自动化各种场景练习 |
| https://www.saucedemo.com | 电商网站演示（登录/购物车/结算） |
| https://demoqa.com | 表单、弹窗、拖拽等 UI 元素练习 |
| https://automationexercise.com | 完整电商流程自动化练习 |

### 社区

- **Stack Overflow** — 遇到问题首选搜索
- **GitHub** — 搜索 "selenium pytest" 或 "appium python" 找优秀开源项目参考
- **测试之家 / TesterHome** — 国内测试社区，中文资源多

---

## 4. 学习建议

### 时间安排

- **每天 1~2 小时**：工作日利用碎片时间学理论，完整时段写代码
- **周末加强练习**：至少一个半天用于实战练习
- **总计约 120~180 小时**完成全部 12 周内容

### 学习方法

1. **动手优先**：每学一个知识点，立即写代码验证
2. **小步快跑**：先跑通最简单的 Demo，再逐步增加复杂度
3. **善用录制工具**：Playwright codegen / Appium Inspector 快速生成骨架代码
4. **重构驱动**：先实现功能，再优化结构（POM、数据驱动等）
5. **建立代码库**：所有练习代码用 Git 管理，方便回顾

### 里程碑检查

| 时间点 | 检查项 |
|--------|--------|
| 第 2 周末 | 所有环境搭建完成，能跑通 Selenium + Playwright + Appium 的 Hello World |
| 第 4 周末 | 能用 Selenium 独立完成一个完整 Web 测试流程 |
| 第 6 周末 | 掌握 POM 模式，项目代码结构清晰 |
| 第 8 周末 | 能独立编写 APP 自动化测试 |
| 第 10 周末 | 测试能在 CI/CD 中自动运行 |
| 第 12 周末 | 完成综合项目，具备独立搭建自动化测试体系的能力，了解 AI 赋能测试实践 |

### 常见误区

| 误区 | 正确做法 |
|------|---------|
| 追求 100% 用例覆盖 | 聚焦高价值场景（P0/P1），ROI 优先 |
| 从一开始就搭建复杂框架 | 先写能跑的脚本，再逐步重构 |
| 只学工具不学原理 | 理解 WebDriver 协议、DOM 结构，遇到问题才能定位 |
| 忽视维护成本 | 写自动化只是开始，维护才是日常 |
| 照抄网上代码不理解 | 每一行都要理解为什么这么写 |

---

## 5. 转型路径总结

```
服务端测试工程师
    │
    ├── 已有能力：Python、接口测试、pytest、CI/CD 概念
    │
    ├── 需要补充：
    │   ├── HTML/CSS/DOM 基础
    │   ├── 浏览器 DevTools 使用
    │   ├── Selenium / Playwright 操作
    │   ├── Appium / 移动端测试
    │   ├── POM 设计模式
    │   ├── UI 测试的思维方式（等待、不稳定性、视觉验证）
    │   └── AI 赋能测试（LLM 用例生成、自愈定位、Agent 测试）
    │
    └── 目标角色：全栈自动化测试工程师
        ├── 能独立搭建 Web + APP 自动化测试框架
        ├── 能将测试集成到 CI/CD 流水线
        ├── 能制定合理的测试策略（分层、混合）
        ├── 能利用 AI 工具提升测试效率
        └── 能输出高质量的测试报告和分析
```

---

> **上一篇**：[06b-ai-testing.md](./06b-ai-testing.md) — AI 赋能测试篇

---

## 附录：系列笔记索引

| # | 文件 | 主题 |
|---|------|------|
| 1 | [01-theory.md](./01-theory.md) | 理论基础 — 测试金字塔、ROI、场景判断 |
| 2 | [02-web-tools.md](./02-web-tools.md) | Web 工具 — Selenium + Playwright |
| 3 | [03-app-tools.md](./03-app-tools.md) | APP 工具 — Appium + Python |
| 4 | [04-frameworks.md](./04-frameworks.md) | 框架工程化 — pytest + POM + 数据驱动 |
| 5 | [05-ci-cd.md](./05-ci-cd.md) | CI/CD — Jenkins / GitHub Actions / Docker |
| 6 | [06-advanced.md](./06-advanced.md) | 进阶实战 — 视觉回归、混合策略、调试 |
| 6.5 | [06b-ai-testing.md](./06b-ai-testing.md) | AI 赋能 — LLM 用例生成、自愈定位、Agent 测试 |
| 7 | [07-learning-plan.md](./07-learning-plan.md) | 学习计划 — 12 周路线图 + 资源推荐 |
