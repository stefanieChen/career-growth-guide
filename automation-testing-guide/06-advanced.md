# 第六篇：进阶实战

> 覆盖视觉回归测试、API + UI 混合策略、性能测试入门、Mock/Stub、日志调试技巧，以及常见坑与解决方案。

---

## 1. 视觉回归测试（Visual Regression Testing）

### 1.1 什么是视觉回归？

检测 UI 是否发生了**非预期的视觉变化**——即使功能正常，但样式错位、字体缺失、布局偏移等问题，传统断言无法发现。

### 1.2 原理

```
基准截图 (baseline)  ──对比──  当前截图 (actual)
                                    ↓
                            差异图 (diff) + 差异百分比
                                    ↓
                        超过阈值 → 测试失败（需人工审核）
```

### 1.3 工具选型

| 工具 | 类型 | 特点 |
|------|------|------|
| **pixelmatch** | 开源库 | 轻量级像素级对比 |
| **Playwright 截图对比** | 内置 | Playwright 原生支持 |
| **Percy (BrowserStack)** | SaaS | 云端对比，CI 集成好 |
| **Applitools Eyes** | SaaS | AI 驱动，智能识别变化 |
| **BackstopJS** | 开源 | 基于 Puppeteer，配置驱动 |

### 1.4 Playwright 内置截图对比

```python
from playwright.sync_api import sync_playwright, expect


def test_homepage_visual(page):
    """首页视觉回归测试。"""
    page.goto("https://example.com")
    # 首次运行会自动生成基准截图，后续运行进行对比
    expect(page).to_have_screenshot(
        "homepage.png",
        max_diff_pixels=100,        # 允许最多 100 个像素差异
        # max_diff_pixel_ratio=0.01  # 或：允许 1% 的像素差异
    )


def test_login_form_visual(page):
    """登录表单视觉回归。"""
    page.goto("https://example.com/login")
    # 只对比特定区域
    login_form = page.locator(".login-form")
    expect(login_form).to_have_screenshot("login-form.png")
```

```bash
# 首次运行：生成基准截图
pytest tests/visual/ --update-snapshots

# 后续运行：与基准对比
pytest tests/visual/
```

### 1.5 Python pixelmatch 方案

```python
from PIL import Image
from pixelmatch.contrib.PIL import pixelmatch


def compare_screenshots(baseline_path: str, actual_path: str, diff_path: str, threshold: float = 0.1) -> int:
    """对比两张截图，返回差异像素数。"""
    img_baseline = Image.open(baseline_path)
    img_actual = Image.open(actual_path)
    img_diff = Image.new("RGBA", img_baseline.size)

    diff_pixels = pixelmatch(
        img_baseline,
        img_actual,
        img_diff,
        threshold=threshold,  # 颜色差异阈值 (0~1)
    )

    img_diff.save(diff_path)
    return diff_pixels


# 使用
diff_count = compare_screenshots(
    "screenshots/baseline/home.png",
    "screenshots/actual/home.png",
    "screenshots/diff/home.png",
)
assert diff_count < 500, f"视觉差异过大: {diff_count} 像素"
```

---

## 2. API + UI 混合测试策略

### 2.1 为什么要混合？

| 纯 UI 测试 | 混合策略 |
|-----------|---------|
| 登录走 UI（慢、脆弱） | 登录走 API（快、稳定） |
| 创建测试数据走 UI | 创建数据走 API |
| 全流程 UI 操作 | 核心验证走 UI，准备工作走 API |
| 每个用例 30s+ | 每个用例 10s 以内 |

### 2.2 实现模式

```python
import requests
from selenium import webdriver
from selenium.webdriver.common.by import By


class TestOrderFlow:
    """订单流程混合测试。"""

    @staticmethod
    def api_login(username: str, password: str) -> dict:
        """通过 API 登录，获取 Token 和 Cookie。"""
        resp = requests.post(
            "https://example.com/api/login",
            json={"username": username, "password": password},
        )
        resp.raise_for_status()
        return resp.json()  # {"token": "xxx", "session_id": "yyy"}

    @staticmethod
    def api_create_product(token: str) -> str:
        """通过 API 创建测试商品，返回商品 ID。"""
        resp = requests.post(
            "https://example.com/api/products",
            json={"name": "测试商品", "price": 99.9},
            headers={"Authorization": f"Bearer {token}"},
        )
        resp.raise_for_status()
        return resp.json()["product_id"]

    def test_purchase_flow(self, web_driver):
        """混合测试：API 准备数据 + UI 验证购买流程。"""
        # === API 层：准备数据（快速、稳定） ===
        auth = self.api_login("buyer", "Test@123")
        product_id = self.api_create_product(auth["token"])

        # === UI 层：注入登录态 ===
        web_driver.get("https://example.com")
        web_driver.add_cookie({
            "name": "session_id",
            "value": auth["session_id"],
            "domain": "example.com",
        })

        # === UI 层：验证购买流程（核心交互） ===
        web_driver.get(f"https://example.com/product/{product_id}")
        web_driver.find_element(By.CSS_SELECTOR, ".buy-now-btn").click()
        web_driver.find_element(By.CSS_SELECTOR, ".confirm-order-btn").click()

        # 断言：订单创建成功
        success_msg = web_driver.find_element(By.CSS_SELECTOR, ".order-success").text
        assert "订单已创建" in success_msg

        # === API 层：清理数据 ===
        requests.delete(
            f"https://example.com/api/products/{product_id}",
            headers={"Authorization": f"Bearer {auth['token']}"},
        )
```

### 2.3 Playwright 的 API 请求

Playwright 内置了 API 请求功能，无需额外 `requests` 库：

```python
from playwright.sync_api import sync_playwright


def test_mixed_strategy():
    """Playwright 混合测试。"""
    with sync_playwright() as p:
        browser = p.chromium.launch()
        context = browser.new_context()

        # 使用 Playwright 的 API 请求（自动携带 Cookie）
        api = context.request

        # API 登录
        response = api.post(
            "https://example.com/api/login",
            data={"username": "admin", "password": "admin123"},
        )
        assert response.ok

        # 此时 context 已有登录 Cookie
        page = context.new_page()
        page.goto("https://example.com/dashboard")  # 直接访问，无需重新登录

        assert "Dashboard" in page.title()

        browser.close()
```

---

## 3. 性能测试入门

### 3.1 前端性能指标

| 指标 | 全称 | 含义 | 目标值 |
|------|------|------|--------|
| **FCP** | First Contentful Paint | 首次内容绘制 | < 1.8s |
| **LCP** | Largest Contentful Paint | 最大内容绘制 | < 2.5s |
| **FID** | First Input Delay | 首次输入延迟 | < 100ms |
| **CLS** | Cumulative Layout Shift | 累计布局偏移 | < 0.1 |
| **TTFB** | Time to First Byte | 首字节时间 | < 800ms |

### 3.2 使用 Playwright 采集性能数据

```python
from playwright.sync_api import sync_playwright


def test_page_performance():
    """采集页面性能指标。"""
    with sync_playwright() as p:
        browser = p.chromium.launch()
        page = browser.new_page()

        page.goto("https://example.com", wait_until="networkidle")

        # 获取 Performance Timing
        timing = page.evaluate("""() => {
            const t = performance.timing;
            return {
                dns: t.domainLookupEnd - t.domainLookupStart,
                tcp: t.connectEnd - t.connectStart,
                ttfb: t.responseStart - t.navigationStart,
                dom_ready: t.domContentLoadedEventEnd - t.navigationStart,
                load: t.loadEventEnd - t.navigationStart,
            };
        }""")

        print(f"DNS 解析: {timing['dns']}ms")
        print(f"TCP 连接: {timing['tcp']}ms")
        print(f"TTFB: {timing['ttfb']}ms")
        print(f"DOM Ready: {timing['dom_ready']}ms")
        print(f"页面加载: {timing['load']}ms")

        # 断言性能要求
        assert timing["load"] < 5000, f"页面加载超过 5 秒: {timing['load']}ms"
        assert timing["ttfb"] < 1000, f"TTFB 超过 1 秒: {timing['ttfb']}ms"

        browser.close()
```

### 3.3 Locust 压力测试入门

```python
# locustfile.py

from locust import HttpUser, task, between


class WebUser(HttpUser):
    """模拟 Web 用户行为。"""
    wait_time = between(1, 3)  # 每次请求间隔 1~3 秒

    def on_start(self):
        """用户启动时登录。"""
        self.client.post("/api/login", json={
            "username": "testuser",
            "password": "Test@123",
        })

    @task(3)
    def view_homepage(self):
        """访问首页（权重 3）。"""
        self.client.get("/")

    @task(2)
    def search(self):
        """搜索操作（权重 2）。"""
        self.client.get("/search?q=test")

    @task(1)
    def view_profile(self):
        """查看个人资料（权重 1）。"""
        self.client.get("/profile")
```

```bash
# 安装
pip install locust

# 启动（Web UI 模式）
locust -f locustfile.py --host=https://example.com
# 访问 http://localhost:8089 设置并发用户数
```

---

## 4. Mock 与 Stub

### 4.1 为什么需要 Mock？

| 场景 | 问题 | Mock 方案 |
|------|------|----------|
| 第三方支付 | 测试环境无法真实支付 | Mock 支付 API 返回成功 |
| 短信验证码 | 无法获取真实短信 | Mock 验证接口，固定验证码 |
| 不稳定的后端服务 | 后端接口经常挂 | Mock 接口返回固定数据 |
| 边界条件 | 难以构造特定错误 | Mock 特定的错误响应 |

### 4.2 Playwright 网络 Mock

```python
from playwright.sync_api import sync_playwright


def test_with_mock_api():
    """Mock 后端 API 响应。"""
    with sync_playwright() as p:
        browser = p.chromium.launch()
        page = browser.new_page()

        # Mock 用户信息 API
        page.route("**/api/user/profile", lambda route: route.fulfill(
            status=200,
            content_type="application/json",
            body='{"name": "测试用户", "vip": true, "balance": 9999.99}',
        ))

        # Mock 图片资源（加速测试）
        page.route("**/*.{png,jpg,jpeg,gif}", lambda route: route.abort())

        # Mock 错误响应（测试错误处理）
        page.route("**/api/orders", lambda route: route.fulfill(
            status=500,
            body='{"error": "服务器内部错误"}',
        ))

        page.goto("https://example.com/dashboard")

        # 验证页面正确显示了 Mock 数据
        assert page.get_by_text("测试用户").is_visible()
        assert page.get_by_text("9999.99").is_visible()

        browser.close()
```

### 4.3 Selenium + mitmproxy 拦截

```python
# 使用 mitmproxy 作为代理拦截和修改请求

from selenium import webdriver

options = webdriver.ChromeOptions()
# 配置代理指向 mitmproxy
options.add_argument("--proxy-server=http://127.0.0.1:8080")
# 忽略证书错误
options.add_argument("--ignore-certificate-errors")

driver = webdriver.Chrome(options=options)
```

---

## 5. 日志与调试技巧

### 5.1 结构化日志

```python
# utils/logger.py

import logging
import os
from datetime import datetime


def setup_logger(name: str = "automation", log_dir: str = "logs") -> logging.Logger:
    """创建结构化日志记录器。"""
    os.makedirs(log_dir, exist_ok=True)

    logger = logging.getLogger(name)
    logger.setLevel(logging.DEBUG)

    # 文件 Handler（详细日志）
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    file_handler = logging.FileHandler(
        f"{log_dir}/test_{timestamp}.log",
        encoding="utf-8",
    )
    file_handler.setLevel(logging.DEBUG)

    # 控制台 Handler（简洁输出）
    console_handler = logging.StreamHandler()
    console_handler.setLevel(logging.INFO)

    # 格式
    formatter = logging.Formatter(
        "%(asctime)s | %(levelname)-8s | %(name)s | %(message)s",
        datefmt="%Y-%m-%d %H:%M:%S",
    )
    file_handler.setFormatter(formatter)
    console_handler.setFormatter(formatter)

    logger.addHandler(file_handler)
    logger.addHandler(console_handler)

    return logger


# 使用
logger = setup_logger()
logger.info("开始执行登录测试")
logger.debug(f"定位元素: #username")
logger.warning("元素加载超过 5 秒")
logger.error("登录失败: 用户名不存在")
```

### 5.2 在 BasePage 中集成日志

```python
# pages/base_page.py（增强版）

import logging
from selenium.webdriver.remote.webdriver import WebDriver
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC


class BasePage:
    """带日志的 Page 基类。"""

    def __init__(self, driver: WebDriver, timeout: int = 10):
        self.driver = driver
        self.wait = WebDriverWait(driver, timeout)
        self.logger = logging.getLogger(self.__class__.__name__)

    def click(self, locator: tuple):
        """点击元素。"""
        self.logger.info(f"点击元素: {locator}")
        try:
            self.wait.until(EC.element_to_be_clickable(locator)).click()
            self.logger.debug(f"点击成功: {locator}")
        except Exception as e:
            self.logger.error(f"点击失败: {locator}, 错误: {e}")
            self.driver.save_screenshot(f"error_click_{locator[1]}.png")
            raise

    def input_text(self, locator: tuple, text: str):
        """输入文本。"""
        self.logger.info(f"输入文本到 {locator}: '{text[:20]}...'")
        element = self.wait.until(EC.visibility_of_element_located(locator))
        element.clear()
        element.send_keys(text)
```

### 5.3 调试技巧速查

| 问题 | 调试方法 |
|------|---------|
| 元素找不到 | `driver.page_source` 查看实际 DOM；检查是否在 iframe 中 |
| 元素不可点击 | 检查是否被遮挡；尝试 JS 点击：`execute_script("arguments[0].click()", el)` |
| 超时失败 | 增大等待时间；检查网络请求是否完成 |
| 运行时报错 | 添加截图；添加日志；用 `breakpoint()` 暂停调试 |
| Headless 行为不同 | 设置固定窗口大小 `--window-size=1920,1080` |
| 元素定位不稳定 | 优先用 ID/data-testid；避免用索引定位 |

### 5.4 交互式调试

```python
# 在测试代码中插入断点
def test_debug_example(web_driver):
    web_driver.get("https://example.com")

    # 方法 1: Python 内置断点
    breakpoint()  # 执行到这里会暂停，可以在控制台交互

    # 方法 2: 暂停浏览器操作（Playwright）
    # page.pause()  # 打开 Playwright Inspector

    # 方法 3: 强制等待（临时调试用）
    import time
    time.sleep(999)  # 浏览器不关闭，可以手动操作查看
```

---

## 6. 常见坑与解决方案

### 6.1 StaleElementReferenceException

**原因**：元素定位后，页面发生了刷新/重渲染，之前的元素引用失效。

```python
# ❌ 有问题的代码
elements = driver.find_elements(By.CSS_SELECTOR, ".item")
driver.find_element(By.CSS_SELECTOR, ".load-more").click()  # 页面重新渲染
elements[0].click()  # StaleElementReferenceException!

# ✅ 解决方案：操作时重新定位
driver.find_element(By.CSS_SELECTOR, ".load-more").click()
wait.until(EC.presence_of_all_elements_located((By.CSS_SELECTOR, ".item")))
driver.find_elements(By.CSS_SELECTOR, ".item")[0].click()  # 重新获取
```

### 6.2 ElementClickInterceptedException

**原因**：元素被其他元素遮挡（如弹窗、浮层、固定导航栏）。

```python
# ✅ 方案 1：先关闭遮挡物
driver.find_element(By.CSS_SELECTOR, ".modal-close").click()
target.click()

# ✅ 方案 2：滚动到元素可见
driver.execute_script("arguments[0].scrollIntoView({block: 'center'});", target)
target.click()

# ✅ 方案 3：JS 直接点击（绕过遮挡检测）
driver.execute_script("arguments[0].click();", target)
```

### 6.3 TimeoutException

**原因**：元素在规定时间内未出现。

```python
# 排查步骤：
# 1. 确认元素是否在 iframe 中
frames = driver.find_elements(By.TAG_NAME, "iframe")
if frames:
    driver.switch_to.frame(frames[0])

# 2. 确认元素是否在新窗口中
if len(driver.window_handles) > 1:
    driver.switch_to.window(driver.window_handles[-1])

# 3. 增大等待时间（调试用）
wait = WebDriverWait(driver, 30)

# 4. 打印页面源码查看
print(driver.page_source[:2000])
```

### 6.4 Flaky Test（不稳定测试）

| 常见原因 | 解决方案 |
|---------|---------|
| 页面加载时间不稳定 | 用显式等待，不用 `time.sleep` |
| 动画效果干扰 | 禁用动画：`driver.execute_script("document.body.style.transition='none'")` |
| 测试数据被其他用例修改 | 每个用例创建独立数据 |
| 日期/时间相关 | Mock 时间，或使用相对时间断言 |
| 网络不稳定 | 重试机制 + 超时时间适当放大 |
| 并行执行冲突 | 数据隔离，独立用户 |

### 6.5 WebView 混合应用测试

```python
# 许多 APP 内嵌了 WebView（如微信小程序、Hybrid APP）

# 获取当前可用的 context
contexts = driver.contexts
# 示例输出: ['NATIVE_APP', 'WEBVIEW_com.example.app']

# 切换到 WebView
driver.switch_to.context('WEBVIEW_com.example.app')
# 现在可以用 CSS/XPath 定位 Web 元素
driver.find_element(By.CSS_SELECTOR, "#web-button").click()

# 切回原生
driver.switch_to.context('NATIVE_APP')
```

---

## 7. 测试策略矩阵

综合本系列所有内容，总结一个完整的测试策略矩阵：

| 层次 | 工具 | 覆盖范围 | 执行频率 | 执行时间 |
|------|------|---------|---------|---------|
| 单元测试 | pytest | 函数/方法 | 每次提交 | 秒级 |
| 接口测试 | requests + pytest | API 逻辑 | 每次提交 | 分钟级 |
| Web UI 冒烟 | Selenium/Playwright | 核心流程 | 每次部署 | 5~10 分钟 |
| Web UI 回归 | Selenium/Playwright | 完整功能 | 每日/每版本 | 30~60 分钟 |
| APP 冒烟 | Appium | 核心流程 | 每次部署 | 10~20 分钟 |
| APP 回归 | Appium | 完整功能 | 每日/每版本 | 1~2 小时 |
| 视觉回归 | Playwright/Percy | 页面样式 | 每次部署 | 5~15 分钟 |
| 性能测试 | Locust/Lighthouse | 响应时间 | 每版本 | 按需 |

---

## 8. 实战练习

### 练习 1：视觉回归

用 Playwright 的截图对比功能，对 3 个核心页面做视觉回归测试。

### 练习 2：混合策略

选择一个完整业务流程（如：注册 → 登录 → 下单 → 查看订单），设计混合测试方案：
- 哪些步骤走 API？
- 哪些步骤走 UI？
- 如何传递状态（Token/Cookie）？

### 练习 3：Mock 实战

使用 Playwright 的 `route` API，Mock 一个接口返回特定数据，验证前端是否正确渲染。

---

> **上一篇**：[05-ci-cd.md](./05-ci-cd.md) — CI/CD 与持续测试篇
> **下一篇**：[06b-ai-testing.md](./06b-ai-testing.md) — AI 赋能测试篇
