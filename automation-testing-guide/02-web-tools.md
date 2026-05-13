# 第二篇：Web 自动化测试工具

> 重点介绍 Selenium WebDriver 和 Playwright 两大主流工具的 Python 用法，以及工具选型思路。

---

## 1. 主流 Web 自动化工具对比

| 特性 | Selenium | Playwright | Cypress |
|------|----------|------------|---------|
| 语言支持 | Python/Java/C#/JS/Ruby | Python/JS/Java/.NET | 仅 JavaScript/TypeScript |
| 浏览器支持 | Chrome/Firefox/Safari/Edge | Chromium/Firefox/WebKit | Chrome/Firefox/Edge |
| 执行速度 | 中等 | 快 | 快 |
| 自动等待 | 需手动处理 | 内置自动等待 | 内置自动等待 |
| 多标签页/iframe | 支持（需切换） | 原生支持（BrowserContext） | 有限支持 |
| 网络拦截 | 需额外配置 | 内置 route API | 内置 intercept |
| 移动端模拟 | 有限 | 内置设备模拟 | 有限 |
| 社区生态 | 最成熟，资料最多 | 快速增长，文档优秀 | 前端社区活跃 |
| 并行执行 | 需 Grid 或 pytest-xdist | 内置并行 | 内置并行 |
| 学习曲线 | 中等 | 较低 | 较低（仅限 JS） |

### 推荐策略

- **入门首选**：Selenium — 资料多，面试常考，行业标准
- **效率优先**：Playwright — 更现代，API 更简洁，自动等待省心
- **前端团队主导**：Cypress — 适合前端工程师自测

---

## 2. Selenium WebDriver

### 2.1 架构原理

```
Python 脚本 → Selenium Client (Python 库)
                    ↓
            WebDriver 协议 (HTTP + JSON)
                    ↓
            浏览器驱动 (ChromeDriver / GeckoDriver)
                    ↓
                实际浏览器
```

Selenium 通过 **WebDriver 协议**（W3C 标准）与浏览器驱动通信，驱动程序再控制浏览器。这也是为什么需要下载对应版本的 ChromeDriver。

### 2.2 环境搭建

```bash
# 安装 selenium
pip install selenium

# Selenium 4.6+ 内置 Selenium Manager，可自动下载驱动
# 如需手动管理驱动，可用 webdriver-manager
pip install webdriver-manager
```

### 2.3 第一个测试：打开百度搜索

```python
from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.common.keys import Keys
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC


def test_baidu_search():
    """在百度搜索'自动化测试'并验证结果页面。"""
    # 启动 Chrome 浏览器
    driver = webdriver.Chrome()

    try:
        # 打开百度
        driver.get("https://www.baidu.com")

        # 定位搜索框并输入关键词
        search_box = driver.find_element(By.ID, "kw")
        search_box.send_keys("自动化测试")
        search_box.send_keys(Keys.ENTER)

        # 等待搜索结果加载
        WebDriverWait(driver, 10).until(
            EC.presence_of_element_located((By.ID, "content_left"))
        )

        # 断言：页面标题包含搜索关键词
        assert "自动化测试" in driver.title, f"标题不符预期: {driver.title}"

        # 断言：搜索结果不为空
        results = driver.find_elements(By.CSS_SELECTOR, "#content_left .result")
        assert len(results) > 0, "搜索结果为空"

        print(f"✅ 搜索成功，找到 {len(results)} 条结果")

    finally:
        driver.quit()


if __name__ == "__main__":
    test_baidu_search()
```

### 2.4 元素定位策略

Selenium 支持 8 种定位方式，按**推荐优先级**排列：

| 优先级 | 定位方式 | 示例 | 适用场景 |
|--------|---------|------|----------|
| ⭐⭐⭐ | `By.ID` | `find_element(By.ID, "login-btn")` | 有唯一 ID 时首选 |
| ⭐⭐⭐ | `By.CSS_SELECTOR` | `find_element(By.CSS_SELECTOR, ".btn-primary")` | 灵活强大，推荐日常使用 |
| ⭐⭐ | `By.XPATH` | `find_element(By.XPATH, "//div[@class='item']")` | 复杂层级关系、文本匹配 |
| ⭐⭐ | `By.NAME` | `find_element(By.NAME, "username")` | 表单元素 |
| ⭐ | `By.CLASS_NAME` | `find_element(By.CLASS_NAME, "error-msg")` | 单个 class |
| ⭐ | `By.TAG_NAME` | `find_element(By.TAG_NAME, "h1")` | 特定标签 |
| ⭐ | `By.LINK_TEXT` | `find_element(By.LINK_TEXT, "下一页")` | 精确链接文本 |
| ⭐ | `By.PARTIAL_LINK_TEXT` | `find_element(By.PARTIAL_LINK_TEXT, "下一")` | 模糊链接文本 |

### CSS Selector 速查

```python
# 基本选择器
driver.find_element(By.CSS_SELECTOR, "#id")           # ID
driver.find_element(By.CSS_SELECTOR, ".class")         # Class
driver.find_element(By.CSS_SELECTOR, "tag")            # 标签

# 属性选择器
driver.find_element(By.CSS_SELECTOR, "[name='email']")             # 属性等于
driver.find_element(By.CSS_SELECTOR, "[class*='btn']")             # 属性包含
driver.find_element(By.CSS_SELECTOR, "[href^='https']")            # 属性以...开头
driver.find_element(By.CSS_SELECTOR, "[data-testid='submit']")     # 自定义属性

# 层级选择器
driver.find_element(By.CSS_SELECTOR, "div > span")         # 直接子元素
driver.find_element(By.CSS_SELECTOR, "div span")           # 后代元素
driver.find_element(By.CSS_SELECTOR, "li:nth-child(2)")    # 第 2 个 li
driver.find_element(By.CSS_SELECTOR, "li:first-child")     # 第 1 个 li
```

### XPath 速查

```python
# 基本路径
driver.find_element(By.XPATH, "//div[@id='main']")           # 属性定位
driver.find_element(By.XPATH, "//input[@type='text']")        # 属性定位

# 文本匹配（CSS 做不到的）
driver.find_element(By.XPATH, "//span[text()='提交']")        # 精确文本
driver.find_element(By.XPATH, "//span[contains(text(),'提交')]")  # 包含文本

# 轴定位（处理复杂 DOM 结构）
driver.find_element(By.XPATH, "//label[text()='用户名']/following-sibling::input")  # 兄弟节点
driver.find_element(By.XPATH, "//td[text()='张三']/../td[3]")  # 父级再定位

# 组合条件
driver.find_element(By.XPATH, "//div[@class='form' and @data-visible='true']")  # AND
driver.find_element(By.XPATH, "//button[@type='submit' or @type='button']")     # OR
```

### 2.5 等待机制

UI 自动化中**最关键的概念之一**——页面元素不是瞬间出现的。

```python
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC

# ❌ 绝对不要用 time.sleep()（除非调试）
import time
time.sleep(3)  # 浪费时间，且不可靠

# ✅ 显式等待（推荐）
wait = WebDriverWait(driver, 10)  # 最多等 10 秒

# 等待元素可见
element = wait.until(EC.visibility_of_element_located((By.ID, "result")))

# 等待元素可点击
button = wait.until(EC.element_to_be_clickable((By.CSS_SELECTOR, ".submit-btn")))

# 等待文本出现
wait.until(EC.text_to_be_present_in_element((By.ID, "status"), "成功"))

# 等待元素消失（如 loading 动画）
wait.until(EC.invisibility_of_element_located((By.CSS_SELECTOR, ".loading")))

# 等待 URL 变化
wait.until(EC.url_contains("/dashboard"))

# ⚠️ 隐式等待（全局设置，不推荐与显式等待混用）
driver.implicitly_wait(10)  # 全局等待 10 秒
```

### 2.6 常用操作

```python
# 基本操作
element.click()                          # 点击
element.send_keys("text")               # 输入
element.clear()                          # 清空输入框
element.text                             # 获取文本
element.get_attribute("href")            # 获取属性值
element.is_displayed()                   # 是否可见
element.is_enabled()                     # 是否可用

# 下拉框
from selenium.webdriver.support.ui import Select
select = Select(driver.find_element(By.ID, "city"))
select.select_by_visible_text("北京")
select.select_by_value("bj")
select.select_by_index(0)

# 弹窗处理
alert = driver.switch_to.alert
alert.accept()       # 确定
alert.dismiss()      # 取消
alert.text           # 获取弹窗文本

# iframe 切换
driver.switch_to.frame("frame-name")     # 通过 name/id
driver.switch_to.frame(0)                # 通过索引
driver.switch_to.default_content()       # 切回主文档

# 多窗口/标签页
original_window = driver.current_window_handle
driver.switch_to.window(driver.window_handles[-1])  # 切到最新标签页
driver.close()                                       # 关闭当前标签页
driver.switch_to.window(original_window)             # 切回原窗口

# 截图
driver.save_screenshot("screenshot.png")

# 执行 JavaScript
driver.execute_script("window.scrollTo(0, document.body.scrollHeight);")  # 滚动到底部
driver.execute_script("arguments[0].click();", element)  # JS 点击（解决遮挡问题）
```

### 2.7 Chrome 选项配置

```python
from selenium import webdriver
from selenium.webdriver.chrome.options import Options

options = Options()
options.add_argument("--headless")                # 无头模式（无 GUI）
options.add_argument("--no-sandbox")              # Docker 中必需
options.add_argument("--disable-dev-shm-usage")   # 防止共享内存不足
options.add_argument("--window-size=1920,1080")   # 设置窗口大小
options.add_argument("--disable-gpu")             # 禁用 GPU 加速
options.add_argument("--incognito")               # 隐私模式
options.add_argument("--lang=zh-CN")              # 设置语言

# 性能优化
options.add_argument("--disable-images")          # 禁用图片加载
options.add_argument("--disable-extensions")      # 禁用扩展

# 防检测
options.add_experimental_option("excludeSwitches", ["enable-automation"])
options.add_experimental_option("useAutomationExtension", False)

driver = webdriver.Chrome(options=options)
```

---

## 3. Playwright

### 3.1 架构原理

```
Python 脚本 → Playwright Client (Python 库)
                    ↓
            CDP / 私有协议（WebSocket）
                    ↓
            浏览器（Chromium / Firefox / WebKit）
```

与 Selenium 的关键区别：
- **直接通过 WebSocket 控制浏览器**，不需要额外的驱动程序
- **浏览器随 Playwright 一起安装**，版本始终匹配
- **内置自动等待**，不需要显式 WebDriverWait

### 3.2 环境搭建

```bash
# 安装 playwright
pip install playwright

# 安装浏览器（Chromium + Firefox + WebKit）
playwright install
```

### 3.3 第一个测试：同样的百度搜索

```python
from playwright.sync_api import sync_playwright


def test_baidu_search_playwright():
    """使用 Playwright 在百度搜索并验证结果。"""
    with sync_playwright() as p:
        # 启动浏览器
        browser = p.chromium.launch(headless=False)  # headless=True 为无头模式
        page = browser.new_page()

        # 打开百度
        page.goto("https://www.baidu.com")

        # 输入并搜索（Playwright 自动等待元素可用）
        page.fill("#kw", "自动化测试")
        page.press("#kw", "Enter")

        # 等待搜索结果加载
        page.wait_for_selector("#content_left .result")

        # 断言
        assert "自动化测试" in page.title()
        results = page.query_selector_all("#content_left .result")
        assert len(results) > 0

        print(f"✅ Playwright 搜索成功，找到 {len(results)} 条结果")

        browser.close()


if __name__ == "__main__":
    test_baidu_search_playwright()
```

### 3.4 Playwright 核心概念

```python
from playwright.sync_api import sync_playwright

with sync_playwright() as p:
    # Browser → BrowserContext → Page 三层结构
    browser = p.chromium.launch()

    # BrowserContext = 独立的浏览器会话（类似隐身窗口）
    context = browser.new_context(
        viewport={"width": 1920, "height": 1080},
        locale="zh-CN",
        timezone_id="Asia/Shanghai",
        # 模拟移动设备
        # **p.devices["iPhone 13"]
    )

    # Page = 一个标签页
    page = context.new_page()
    page.goto("https://example.com")

    # 同一 context 下的多个 page 共享 Cookie 和 Storage
    page2 = context.new_page()  # 另一个标签页，共享登录态

    context.close()
    browser.close()
```

### 3.5 Playwright Locator（推荐用法）

Playwright 推荐使用 **Locator API**，它比 `query_selector` 更强大：

```python
# 文本定位（最直观）
page.get_by_text("登录")
page.get_by_text("登录", exact=True)     # 精确匹配

# Role 定位（语义化，推荐）
page.get_by_role("button", name="提交")
page.get_by_role("link", name="首页")
page.get_by_role("textbox", name="用户名")

# Test ID 定位（最稳定，需要开发配合添加 data-testid）
page.get_by_test_id("login-button")

# Label 定位（表单元素）
page.get_by_label("用户名")
page.get_by_placeholder("请输入手机号")

# CSS / XPath（兜底方案）
page.locator("css=#login-btn")
page.locator("xpath=//button[text()='登录']")

# 链式过滤
page.get_by_role("listitem").filter(has_text="Python").get_by_role("link")
```

### 3.6 Playwright 特色功能

```python
# 1. 网络拦截（Mock API 响应）
def handle_route(route):
    route.fulfill(
        status=200,
        content_type="application/json",
        body='{"success": true, "user": "test"}'
    )

page.route("**/api/login", handle_route)

# 2. 录制生成代码
# 命令行直接录制操作，自动生成 Python 代码
# playwright codegen https://www.baidu.com

# 3. Trace Viewer（调试神器）
context = browser.new_context()
context.tracing.start(screenshots=True, snapshots=True, sources=True)
# ... 执行测试操作 ...
context.tracing.stop(path="trace.zip")
# 查看：playwright show-trace trace.zip

# 4. 截图与录屏
page.screenshot(path="page.png", full_page=True)  # 全页截图

context = browser.new_context(record_video_dir="videos/")
# ... 执行操作 ...
context.close()  # 视频保存在 videos/ 目录

# 5. 存储状态（跳过重复登录）
# 登录后保存状态
context.storage_state(path="auth_state.json")

# 下次直接加载状态，跳过登录
context2 = browser.new_context(storage_state="auth_state.json")
```

### 3.7 Codegen — 录制回放工具

Playwright 内置的录制工具非常适合快速生成测试骨架：

```bash
# 启动录制，操作浏览器后自动生成 Python 代码
playwright codegen https://www.baidu.com

# 指定输出文件
playwright codegen --target python -o test_recorded.py https://www.baidu.com

# 模拟设备录制
playwright codegen --device "iPhone 13" https://www.baidu.com
```

> 💡 **录制生成的代码仅作骨架参考**，实际使用时需要添加断言、参数化、封装等。

---

## 4. Selenium vs Playwright 选型指南

| 场景 | 推荐 | 原因 |
|------|------|------|
| 团队已有 Selenium 框架 | Selenium | 迁移成本高，继续维护即可 |
| 新项目从零搭建 | Playwright | 更现代，开发效率高 |
| 需要跨浏览器（含 Safari） | Playwright | 原生支持 WebKit |
| 需要网络拦截/Mock | Playwright | 内置 route API |
| 面试准备 | Selenium | 行业认知度高，面试常考 |
| 与 Appium 共用框架 | Selenium | Appium 基于 WebDriver 协议 |
| CI/CD 无头模式 | 都可以 | 两者都支持 headless |

### 实用建议

> 如果你是刚入门 UI 自动化，**建议先学 Selenium**（理解底层原理），**再学 Playwright**（提升效率）。两者核心思想一致，学会一个，切换另一个很快。

---

## 5. 实战练习

### 练习 1：Selenium 基础

用 Selenium 完成以下任务：
1. 打开 `https://www.baidu.com`
2. 搜索 "Python Selenium 教程"
3. 断言搜索结果数量 > 0
4. 截图保存

### 练习 2：Playwright 基础

用 Playwright 完成以下任务：
1. 使用 `codegen` 录制在百度搜索的操作
2. 在生成的代码基础上添加断言
3. 使用 Trace Viewer 查看测试过程

### 练习 3：对比体验

分别用 Selenium 和 Playwright 完成同一个登录场景（可用测试网站如 `https://the-internet.herokuapp.com/login`），对比：
- 代码量
- 等待机制的差异
- 调试体验

---

> **上一篇**：[01-theory.md](./01-theory.md) — 理论基础篇
> **下一篇**：[03-app-tools.md](./03-app-tools.md) — APP 自动化工具篇
