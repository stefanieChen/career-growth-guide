# 第 6.5 篇：AI 赋能测试

> 介绍如何利用大语言模型（LLM）、机器学习、计算机视觉等 AI 技术提升自动化测试效率，涵盖工具、框架、实战代码与落地策略。

---

## 1. AI + 测试：全景图

AI 正在从多个维度重塑测试工作流：

```
                        AI 赋能测试全景
    ┌──────────────────────────────────────────────┐
    │                                              │
    │  ┌─────────────┐  ┌──────────────┐  ┌──────────────┐
    │  │ 测试用例生成 │  │ 智能元素定位  │  │ 缺陷预测与分析│
    │  │ (LLM)       │  │ (CV / DOM AI)│  │ (ML 模型)    │
    │  └─────────────┘  └──────────────┘  └──────────────┘
    │                                              │
    │  ┌─────────────┐  ┌──────────────┐  ┌──────────────┐
    │  │ 自愈定位器   │  │ 视觉AI测试   │  │ 测试报告摘要  │
    │  │ (Self-heal) │  │ (Applitools) │  │ (LLM 总结)   │
    │  └─────────────┘  └──────────────┘  └──────────────┘
    │                                              │
    │  ┌─────────────┐  ┌──────────────┐  ┌──────────────┐
    │  │ 代码审查辅助 │  │ Flaky 检测   │  │ 自然语言→脚本 │
    │  │ (Copilot)   │  │ (统计+ML)    │  │ (LLM Agent)  │
    │  └─────────────┘  └──────────────┘  └──────────────┘
    └──────────────────────────────────────────────┘
```

---

## 2. LLM 辅助测试用例生成

### 2.1 思路

将需求文档 / API 定义 / 页面结构喂给大语言模型，让它自动生成测试用例和测试代码。

### 2.2 使用 OpenAI API 生成用例

```python
"""
使用 OpenAI GPT 从需求描述自动生成 pytest 测试用例。
需要: pip install openai
"""
import os
from openai import OpenAI


def generate_test_cases(requirement: str, framework: str = "pytest + selenium") -> str:
    """根据需求描述生成自动化测试用例代码。"""
    client = OpenAI(api_key=os.environ["OPENAI_API_KEY"])

    prompt = f"""你是一位资深自动化测试工程师。请根据以下需求，使用 {framework} 生成完整的自动化测试代码。

要求：
1. 使用 Page Object Model 模式
2. 包含正向和异常场景
3. 使用 pytest 参数化覆盖边界值
4. 包含显式等待
5. 添加中文注释和 docstring

需求描述：
{requirement}

请生成完整的、可直接运行的 Python 测试代码。"""

    response = client.chat.completions.create(
        model="gpt-4o",
        messages=[
            {"role": "system", "content": "你是一个自动化测试专家，只输出 Python 代码。"},
            {"role": "user", "content": prompt},
        ],
        temperature=0.3,
    )

    return response.choices[0].message.content


# 使用示例
requirement = """
用户登录功能：
- 输入手机号和密码登录
- 手机号为 11 位数字
- 密码长度 8~20 位，需包含字母和数字
- 连续 5 次输入错误密码，账号锁定 30 分钟
- 登录成功后跳转到首页，显示用户昵称
"""

code = generate_test_cases(requirement)
print(code)
```

### 2.3 从 Swagger/OpenAPI 生成接口测试

```python
"""
解析 OpenAPI 规范，自动生成接口测试用例骨架。
"""
import json
from openai import OpenAI


def generate_api_tests_from_swagger(swagger_path: str) -> str:
    """从 Swagger JSON 文件生成接口测试代码。"""
    with open(swagger_path, "r", encoding="utf-8") as f:
        spec = json.load(f)

    # 只取 paths 部分，避免 token 过长
    paths_summary = {}
    for path, methods in spec.get("paths", {}).items():
        paths_summary[path] = {}
        for method, details in methods.items():
            paths_summary[path][method] = {
                "summary": details.get("summary", ""),
                "parameters": details.get("parameters", []),
                "requestBody": details.get("requestBody", {}),
                "responses": list(details.get("responses", {}).keys()),
            }

    client = OpenAI()
    response = client.chat.completions.create(
        model="gpt-4o",
        messages=[
            {"role": "system", "content": "你是接口测试专家，生成 pytest + requests 测试代码。"},
            {"role": "user", "content": f"根据以下 API 定义生成测试用例：\n{json.dumps(paths_summary, indent=2, ensure_ascii=False)}"},
        ],
        temperature=0.2,
    )
    return response.choices[0].message.content
```

### 2.4 本地模型方案（无需 API Key）

```python
"""
使用本地 Ollama 运行的模型生成测试用例，无需外网/付费。
需要：先安装 Ollama (https://ollama.com) 并拉取模型。
"""
import requests


def generate_with_ollama(prompt: str, model: str = "qwen2.5:14b") -> str:
    """调用本地 Ollama 模型生成测试代码。"""
    response = requests.post(
        "http://localhost:11434/api/generate",
        json={
            "model": model,
            "prompt": prompt,
            "stream": False,
            "options": {"temperature": 0.3},
        },
    )
    response.raise_for_status()
    return response.json()["response"]


# 使用
result = generate_with_ollama(
    "请为电商网站的购物车功能编写 3 个 Selenium + pytest 测试用例，使用 POM 模式。"
)
print(result)
```

---

## 3. 智能元素定位与自愈（Self-Healing）

### 3.1 问题背景

UI 自动化最大的维护成本来源：**元素定位器失效**。按钮的 ID 改了、class 名变了、DOM 结构调整了——测试就挂了。

### 3.2 自愈定位器原理

```
1. 记录元素的多种属性（ID、class、text、XPath、CSS、位置、相邻元素等）
2. 优先用主定位器
3. 主定位器失败时，用备选属性组合重新匹配
4. 找到匹配元素后自动修复并记录日志
```

### 3.3 Python 实现简易自愈定位器

```python
"""
自愈定位器：主定位器失效时自动尝试备选策略。
"""
import logging
from dataclasses import dataclass, field
from selenium.webdriver.remote.webdriver import WebDriver
from selenium.webdriver.remote.webelement import WebElement
from selenium.webdriver.common.by import By

logger = logging.getLogger("self_healing")


@dataclass
class SmartLocator:
    """支持自愈的智能定位器。"""

    name: str
    primary: tuple  # (By, value)
    fallbacks: list = field(default_factory=list)  # [(By, value), ...]
    last_successful: tuple = None

    def find(self, driver: WebDriver, timeout: int = 10) -> WebElement:
        """尝试主定位器，失败则逐一尝试备选定位器。"""
        # 如果上次有自愈记录，优先用上次成功的
        strategies = [self.primary]
        if self.last_successful and self.last_successful != self.primary:
            strategies.insert(0, self.last_successful)
        strategies.extend(self.fallbacks)

        for strategy in strategies:
            try:
                element = driver.find_element(*strategy)
                if element.is_displayed():
                    if strategy != self.primary:
                        logger.warning(
                            f"🔧 [{self.name}] 自愈成功: 主定位 {self.primary} 失败，"
                            f"使用备选 {strategy}"
                        )
                        self.last_successful = strategy
                    return element
            except Exception:
                continue

        raise Exception(f"❌ [{self.name}] 所有定位策略均失败: {strategies}")


# 使用示例
login_button = SmartLocator(
    name="登录按钮",
    primary=(By.ID, "login-btn"),
    fallbacks=[
        (By.CSS_SELECTOR, "[data-testid='login']"),
        (By.XPATH, "//button[contains(text(), '登录')]"),
        (By.CSS_SELECTOR, "button.btn-primary[type='submit']"),
    ],
)

# element = login_button.find(driver)
# element.click()
```

### 3.4 基于 DOM 相似度的智能匹配

```python
"""
使用元素属性向量计算 DOM 相似度，找到最接近的元素。
适用于 UI 改版后的元素重新匹配。
"""
from difflib import SequenceMatcher


def element_similarity(attributes_a: dict, attributes_b: dict) -> float:
    """计算两个元素的属性相似度 (0~1)。"""
    score = 0.0
    weights = {
        "tag": 0.15,
        "text": 0.30,
        "id": 0.20,
        "class": 0.15,
        "name": 0.10,
        "href": 0.10,
    }

    for attr, weight in weights.items():
        val_a = attributes_a.get(attr, "")
        val_b = attributes_b.get(attr, "")
        if val_a and val_b:
            ratio = SequenceMatcher(None, str(val_a), str(val_b)).ratio()
            score += ratio * weight
        elif not val_a and not val_b:
            score += weight  # 两者都没有该属性，视为匹配

    return score


def find_best_match(driver, target_attrs: dict, threshold: float = 0.6) -> list:
    """在当前页面中找到与目标属性最匹配的元素。"""
    candidates = []
    elements = driver.find_elements(By.XPATH, "//*")

    for el in elements:
        try:
            el_attrs = {
                "tag": el.tag_name,
                "text": el.text[:100] if el.text else "",
                "id": el.get_attribute("id") or "",
                "class": el.get_attribute("class") or "",
                "name": el.get_attribute("name") or "",
                "href": el.get_attribute("href") or "",
            }
            sim = element_similarity(target_attrs, el_attrs)
            if sim >= threshold:
                candidates.append((sim, el, el_attrs))
        except Exception:
            continue

    candidates.sort(key=lambda x: x[0], reverse=True)
    return candidates[:5]  # 返回 Top 5 候选
```

### 3.5 商业/开源工具

| 工具 | 类型 | 自愈能力 | 说明 |
|------|------|---------|------|
| **Healenium** | 开源 | ✅ Selenium 插件 | 基于 ML 的自愈定位器，与 Selenium 无缝集成 |
| **Testim** | SaaS | ✅ AI 驱动 | 智能定位 + 自愈 + 录制 |
| **Mabl** | SaaS | ✅ 全自动 | AI 原生测试平台 |
| **Applitools** | SaaS | ✅ 视觉AI | 视觉回归 + 智能定位 |
| **Katalon** | 免费/付费 | ✅ 内置 | 带 AI 自愈的低代码测试平台 |

#### Healenium 集成示例（Java 生态为主，Python 可通过 REST API 调用）

```bash
# Docker 启动 Healenium 后端
docker-compose -f healenium-docker-compose.yml up -d
```

---

## 4. AI 视觉测试

### 4.1 传统截图对比 vs AI 视觉测试

| 维度 | 像素对比（pixelmatch） | AI 视觉（Applitools Eyes） |
|------|----------------------|--------------------------|
| 抗干扰 | 低——日期、广告变化都会误报 | 高——AI 忽略动态内容 |
| 跨分辨率 | 需要精确匹配 | 支持不同分辨率对比 |
| 维护成本 | 高——基准图频繁更新 | 低——AI 自动学习合理变化 |
| 成本 | 免费 | 商业付费 |

### 4.2 使用 Applitools Eyes

```python
"""
Applitools Eyes — AI 驱动的视觉测试。
需要：pip install eyes-selenium
"""
from applitools.selenium import Eyes, Target
from selenium import webdriver


def test_visual_with_applitools():
    """AI 视觉回归测试。"""
    driver = webdriver.Chrome()
    eyes = Eyes()
    eyes.api_key = "YOUR_APPLITOOLS_API_KEY"  # 环境变量: APPLITOOLS_API_KEY

    try:
        eyes.open(
            driver,
            app_name="我的电商网站",
            test_name="首页视觉测试",
            viewport_size={"width": 1920, "height": 1080},
        )

        driver.get("https://example.com")

        # 全页检查
        eyes.check("首页全貌", Target.window().fully())

        # 特定区域检查（忽略动态内容）
        eyes.check(
            "导航栏",
            Target.region(".navbar").ignore(".dynamic-ad"),
        )

        # 带布局匹配（允许文本变化，只检查布局）
        eyes.check(
            "商品列表",
            Target.region(".product-list").layout(),
        )

        eyes.close()

    finally:
        eyes.abort()
        driver.quit()
```

### 4.3 OCR + 图像识别辅助测试

```python
"""
使用 OCR 从截图中提取文本进行断言。
适用场景：Canvas 渲染的内容、验证码识别、图片中的文字验证。
需要：pip install pytesseract Pillow
系统依赖：安装 Tesseract-OCR (https://github.com/tesseract-ocr/tesseract)
"""
import pytesseract
from PIL import Image


def extract_text_from_screenshot(image_path: str, lang: str = "chi_sim+eng") -> str:
    """从截图中提取文字。"""
    image = Image.open(image_path)
    text = pytesseract.image_to_string(image, lang=lang)
    return text.strip()


def test_canvas_content():
    """验证 Canvas 渲染的文本内容。"""
    # 假设已截图保存到 screenshot.png
    text = extract_text_from_screenshot("screenshot.png")
    assert "订单号" in text, f"截图中未找到'订单号'，OCR 结果: {text}"
```

---

## 5. LLM Agent 自动化测试（自然语言驱动）

### 5.1 概念

让 LLM 像人一样"看"页面、"想"下一步操作、"做"点击输入——实现**自然语言描述 → 自动执行测试**。

### 5.2 架构

```
自然语言指令: "登录网站，搜索 iPhone，加入购物车"
        ↓
    LLM Agent（GPT-4o / Claude）
        ↓
    解析为操作序列:
    1. 打开 URL
    2. 定位用户名输入框 → 输入
    3. 定位密码输入框 → 输入
    4. 点击登录按钮
    5. 定位搜索框 → 输入 "iPhone"
    6. 点击搜索
    7. 点击"加入购物车"按钮
        ↓
    Playwright / Selenium 执行
        ↓
    返回执行结果 + 截图
```

### 5.3 简易实现：LLM + Playwright

```python
"""
LLM 驱动的自动化测试 Agent 原型。
通过自然语言指令操作浏览器。
"""
import json
from openai import OpenAI
from playwright.sync_api import sync_playwright, Page


SYSTEM_PROMPT = """你是一个浏览器自动化 Agent。根据用户指令和当前页面信息，返回下一步操作。

返回格式（严格 JSON）：
{"action": "goto", "url": "https://..."}
{"action": "click", "selector": "CSS选择器或文本描述"}
{"action": "fill", "selector": "CSS选择器", "value": "输入内容"}
{"action": "wait", "selector": "CSS选择器"}
{"action": "assert_text", "selector": "CSS选择器", "expected": "预期文本"}
{"action": "screenshot", "name": "截图名"}
{"action": "done", "summary": "任务完成摘要"}

注意：
- selector 优先使用 data-testid、id、明确的 CSS 选择器
- 如果需要基于文本定位，使用 text=xxx 格式
- 每次只返回一个操作
"""


class AITestAgent:
    """LLM 驱动的浏览器测试 Agent。"""

    def __init__(self, model: str = "gpt-4o"):
        self.client = OpenAI()
        self.model = model
        self.history = []

    def get_page_context(self, page: Page) -> str:
        """获取当前页面的精简上下文。"""
        title = page.title()
        url = page.url

        # 提取可交互元素
        interactive = page.evaluate("""() => {
            const elements = [];
            const selectors = 'a, button, input, select, textarea, [role="button"], [onclick]';
            document.querySelectorAll(selectors).forEach((el, i) => {
                if (i > 50) return;  // 限制数量
                const info = {
                    tag: el.tagName.toLowerCase(),
                    text: (el.textContent || '').trim().substring(0, 50),
                    id: el.id || '',
                    type: el.type || '',
                    placeholder: el.placeholder || '',
                    name: el.name || '',
                    href: el.href || '',
                    testid: el.getAttribute('data-testid') || '',
                };
                elements.push(info);
            });
            return elements;
        }""")

        return f"URL: {url}\nTitle: {title}\n可交互元素:\n{json.dumps(interactive, ensure_ascii=False, indent=2)}"

    def decide_next_action(self, task: str, page: Page) -> dict:
        """让 LLM 决定下一步操作。"""
        context = self.get_page_context(page)

        self.history.append({
            "role": "user",
            "content": f"任务: {task}\n\n当前页面状态:\n{context}\n\n请返回下一步操作（JSON）。",
        })

        response = self.client.chat.completions.create(
            model=self.model,
            messages=[{"role": "system", "content": SYSTEM_PROMPT}] + self.history,
            temperature=0.1,
            response_format={"type": "json_object"},
        )

        action_text = response.choices[0].message.content
        self.history.append({"role": "assistant", "content": action_text})

        return json.loads(action_text)

    def execute_action(self, page: Page, action: dict):
        """在浏览器中执行 Agent 决定的操作。"""
        act = action["action"]

        if act == "goto":
            page.goto(action["url"], wait_until="domcontentloaded")
        elif act == "click":
            page.click(action["selector"])
        elif act == "fill":
            page.fill(action["selector"], action["value"])
        elif act == "wait":
            page.wait_for_selector(action["selector"])
        elif act == "assert_text":
            actual = page.text_content(action["selector"])
            assert action["expected"] in actual, f"断言失败: '{action['expected']}' not in '{actual}'"
        elif act == "screenshot":
            page.screenshot(path=f"{action['name']}.png")
        elif act == "done":
            print(f"✅ Agent 完成: {action['summary']}")

    def run(self, task: str, start_url: str, max_steps: int = 20):
        """执行自然语言测试任务。"""
        with sync_playwright() as p:
            browser = p.chromium.launch(headless=False)
            page = browser.new_page()
            page.goto(start_url, wait_until="domcontentloaded")

            for step in range(max_steps):
                action = self.decide_next_action(task, page)
                print(f"Step {step + 1}: {action}")

                self.execute_action(page, action)

                if action["action"] == "done":
                    break

                page.wait_for_timeout(1000)  # 等待页面响应

            browser.close()


# 使用
# agent = AITestAgent()
# agent.run(
#     task="登录网站（用户名 admin，密码 admin123），然后验证首页显示'欢迎'",
#     start_url="https://example.com/login",
# )
```

### 5.4 开源 AI 测试 Agent 框架

| 项目 | 地址 | 特点 |
|------|------|------|
| **browser-use** | github.com/browser-use/browser-use | LLM + Playwright，Python 原生，支持多种模型 |
| **LaVague** | github.com/lavague-ai/LaVague | 自然语言驱动浏览器，支持本地模型 |
| **Agent-E** | github.com/EmergenceAI/Agent-E | 基于 AutoGen 的 Web Agent |
| **Skyvern** | github.com/Skyvern-AI/skyvern | 视觉 + LLM 的浏览器自动化 |

```python
# browser-use 示例（极简）
# pip install browser-use

from browser_use import Agent
from langchain_openai import ChatOpenAI
import asyncio


async def main():
    agent = Agent(
        task="去百度搜索'Python自动化测试'，告诉我第一条结果的标题",
        llm=ChatOpenAI(model="gpt-4o"),
    )
    result = await agent.run()
    print(result)


asyncio.run(main())
```

---

## 6. AI 辅助 Flaky Test 检测与分析

### 6.1 统计方法检测 Flaky Tests

```python
"""
分析历史测试结果，识别 Flaky（不稳定）测试。
"""
import json
from collections import defaultdict
from dataclasses import dataclass


@dataclass
class TestResult:
    """单次测试结果。"""
    name: str
    passed: bool
    duration: float
    timestamp: str


def detect_flaky_tests(results: list[TestResult], min_runs: int = 5, flaky_threshold: float = 0.1) -> list[dict]:
    """
    检测 Flaky 测试。
    flaky_threshold: 失败率在 (threshold, 1-threshold) 区间内视为 flaky。
    """
    stats = defaultdict(lambda: {"pass": 0, "fail": 0, "durations": []})

    for r in results:
        key = r.name
        if r.passed:
            stats[key]["pass"] += 1
        else:
            stats[key]["fail"] += 1
        stats[key]["durations"].append(r.duration)

    flaky_tests = []
    for name, s in stats.items():
        total = s["pass"] + s["fail"]
        if total < min_runs:
            continue

        fail_rate = s["fail"] / total
        if flaky_threshold < fail_rate < (1 - flaky_threshold):
            flaky_tests.append({
                "name": name,
                "total_runs": total,
                "pass_count": s["pass"],
                "fail_count": s["fail"],
                "fail_rate": round(fail_rate, 3),
                "avg_duration": round(sum(s["durations"]) / len(s["durations"]), 2),
                "duration_variance": round(
                    sum((d - sum(s["durations"]) / len(s["durations"])) ** 2 for d in s["durations"])
                    / len(s["durations"]),
                    2,
                ),
            })

    return sorted(flaky_tests, key=lambda x: x["fail_rate"], reverse=True)
```

### 6.2 LLM 分析失败根因

```python
"""
让 LLM 分析测试失败日志，给出可能的根因和修复建议。
"""
from openai import OpenAI


def analyze_failure(test_name: str, error_log: str, page_source_snippet: str = "") -> str:
    """使用 LLM 分析测试失败原因。"""
    client = OpenAI()

    prompt = f"""你是自动化测试专家。请分析以下测试失败，给出根因和修复建议。

测试名称: {test_name}

错误日志:
```
{error_log}
```

页面源码片段（可能相关）:
```html
{page_source_snippet[:3000]}
```

请从以下角度分析：
1. 最可能的失败原因
2. 是否是 Flaky（不稳定）问题
3. 具体的修复建议（给出代码示例）
4. 如何预防类似问题
"""

    response = client.chat.completions.create(
        model="gpt-4o",
        messages=[{"role": "user", "content": prompt}],
        temperature=0.2,
    )
    return response.choices[0].message.content


# 使用
# analysis = analyze_failure(
#     test_name="test_checkout_flow",
#     error_log="TimeoutException: Element #pay-btn not found after 10s",
#     page_source_snippet=driver.page_source[:3000],
# )
# print(analysis)
```

---

## 7. AI 辅助测试报告分析与摘要

### 7.1 自动生成测试报告摘要

```python
"""
解析 pytest + Allure 的测试结果，用 LLM 生成人类可读的测试报告摘要。
"""
import json
import os
from pathlib import Path
from openai import OpenAI


def parse_allure_results(results_dir: str) -> dict:
    """解析 Allure 结果目录，提取关键信息。"""
    results = {"passed": [], "failed": [], "broken": [], "skipped": []}

    for file in Path(results_dir).glob("*-result.json"):
        with open(file, "r", encoding="utf-8") as f:
            data = json.load(f)
            status = data.get("status", "unknown")
            info = {
                "name": data.get("name", "unknown"),
                "full_name": data.get("fullName", ""),
                "status": status,
                "duration_ms": data.get("time", {}).get("duration", 0),
                "status_message": data.get("statusDetails", {}).get("message", ""),
            }
            if status in results:
                results[status].append(info)

    return results


def generate_report_summary(results: dict) -> str:
    """用 LLM 生成测试报告摘要。"""
    total = sum(len(v) for v in results.values())
    failed_details = json.dumps(results["failed"][:10], ensure_ascii=False, indent=2)

    client = OpenAI()
    prompt = f"""请根据以下自动化测试结果，生成一份简洁的中文测试报告摘要。

统计数据:
- 总计: {total} 个用例
- 通过: {len(results['passed'])}
- 失败: {len(results['failed'])}
- 错误: {len(results['broken'])}
- 跳过: {len(results['skipped'])}

失败用例详情（最多 10 个）:
{failed_details}

要求：
1. 概述测试整体状况
2. 列出关键失败点和可能原因
3. 给出优先修复建议
4. 语气专业、简洁
"""

    response = client.chat.completions.create(
        model="gpt-4o",
        messages=[{"role": "user", "content": prompt}],
        temperature=0.3,
    )
    return response.choices[0].message.content


# 使用
# results = parse_allure_results("allure-results/")
# summary = generate_report_summary(results)
# print(summary)
```

---

## 8. AI 编码助手提效

### 8.1 GitHub Copilot / Cursor / Windsurf

这些 AI 编码助手可以显著加速测试代码编写：

| 场景 | 使用方式 |
|------|---------|
| 编写 Page Object | 输入类名和定位器注释，自动补全方法 |
| 编写断言 | 写完操作代码后，自动建议合适的断言 |
| 生成测试数据 | 描述数据格式，自动生成 YAML/CSV |
| 修复报错 | 粘贴错误信息，AI 直接给出修复方案 |
| 重构代码 | 选中代码，要求重构为 POM 或添加等待 |

### 8.2 提效最佳实践

```python
# 💡 技巧 1：写好注释，让 AI 生成实现
class CheckoutPage(BasePage):
    """结算页面。"""

    # 定位器
    ADDRESS_INPUT = (By.ID, "address")
    COUPON_INPUT = (By.ID, "coupon-code")
    APPLY_COUPON_BTN = (By.CSS_SELECTOR, ".apply-coupon")
    TOTAL_PRICE = (By.CSS_SELECTOR, ".total-price")
    PAY_BTN = (By.ID, "pay-now")

    # 写到这里，AI 助手通常会自动补全以下方法：
    # def fill_address(self, address: str): ...
    # def apply_coupon(self, code: str): ...
    # def get_total_price(self) -> str: ...
    # def submit_payment(self): ...


# 💡 技巧 2：用自然语言注释描述复杂逻辑
# 滚动页面直到找到包含指定文本的元素，最多滚动 10 次
# AI 会生成完整的 while 循环 + 滚动 + 查找逻辑


# 💡 技巧 3：让 AI 生成测试数据
# 生成 20 组用户注册测试数据，包含：
# - 合法手机号（1开头11位）
# - 合法密码（8~20位，含字母和数字）
# - 昵称（2~20个中文字符）
# - 邮箱
```

---

## 9. AI 测试工具生态速查

| 分类 | 工具 | 说明 | 费用 |
|------|------|------|------|
| **用例生成** | GPT-4 / Claude / Qwen | 从需求生成测试代码 | API 按量付费 / 本地免费 |
| **AI 视觉测试** | Applitools Eyes | AI 驱动的视觉回归 | 免费额度 + 付费 |
| **自愈定位器** | Healenium | Selenium 自愈插件 | 开源 |
| **AI 浏览器 Agent** | browser-use / LaVague | 自然语言驱动测试 | 开源（需 LLM API） |
| **智能测试平台** | Testim / Mabl | AI 原生测试平台 | SaaS 付费 |
| **代码补全** | Copilot / Cursor / Windsurf | 编写测试代码加速 | 订阅制 |
| **OCR 辅助** | Tesseract / PaddleOCR | 图像文字识别 | 开源 |
| **Flaky 检测** | 自建 + LLM 分析 | 统计 + AI 根因分析 | 开源 + LLM API |
| **缺陷预测** | scikit-learn + 历史数据 | 预测高风险模块 | 开源 |

---

## 10. 落地策略与注意事项

### 10.1 分阶段落地

```
阶段 1（立即）  → AI 编码助手（Copilot/Cursor）提升编码效率
阶段 2（1~2月） → LLM 辅助用例生成、失败分析、报告摘要
阶段 3（3~6月） → 自愈定位器、AI 视觉测试
阶段 4（探索）  → LLM Agent 自然语言驱动测试
```

### 10.2 注意事项

| 注意点 | 说明 |
|--------|------|
| **AI 生成的代码必须人工审核** | LLM 可能生成看似正确但逻辑有误的代码 |
| **不要完全依赖 AI** | AI 是辅助工具，不能替代测试设计思维 |
| **数据安全** | 不要将敏感数据（密码、内部 API）发送给外部 LLM |
| **本地模型优先** | 涉及内部代码时，优先使用 Ollama 等本地部署方案 |
| **成本控制** | GPT-4o API 调用有成本，大规模使用需评估费用 |
| **可复现性** | AI 生成的测试结果应可重复，设置低 temperature |

### 10.3 ROI 评估

| AI 应用 | 投入 | 预期收益 |
|---------|------|---------|
| 编码助手 | $20/月 | 编码效率提升 30~50% |
| 用例生成 | API 费用 ~$50/月 | 用例设计时间减少 40% |
| 失败分析 | API 费用 ~$30/月 | 排障时间减少 50% |
| 自愈定位 | 开发 2~3 天 | 维护工作量减少 30% |
| 视觉 AI | Applitools ~$150/月 | 视觉 Bug 检出率提升 |

---

## 11. 实战练习

### 练习 1：LLM 生成测试用例

选一个你熟悉的功能需求，用 GPT/Claude/本地 Ollama 模型生成测试用例，对比 AI 生成 vs 手写的差异。

### 练习 2：自愈定位器

实现本文的 `SmartLocator` 类，在真实网站上测试：故意修改主定位器，验证自愈是否生效。

### 练习 3：失败分析 Agent

收集最近 5 次测试失败的日志，用 LLM 分析根因，评估分析质量。

### 练习 4：browser-use 体验

安装 `browser-use`，用自然语言指令完成一个完整的测试场景（如百度搜索），感受 AI Agent 测试的能力与局限。

---

> **上一篇**：[06-advanced.md](./06-advanced.md) — 进阶实战篇
> **下一篇**：[07-learning-plan.md](./07-learning-plan.md) — 学习计划篇
