# 第四篇：测试框架与工程化

> 以 pytest 为核心，介绍 Page Object Model、数据驱动、关键字驱动等设计模式，以及 Allure 测试报告。

---

## 1. 为什么需要测试框架？

写了几十个自动化用例后，你会遇到这些问题：

| 问题 | 没有框架 | 有框架 |
|------|---------|--------|
| 用例管理 | 脚本散落各处 | 按模块/功能组织 |
| 前置/后置操作 | 每个用例重复写 setup/teardown | Fixture 统一管理 |
| 测试数据 | 硬编码在代码里 | 数据与代码分离 |
| 报告输出 | print 输出 | 结构化 HTML/Allure 报告 |
| 失败重试 | 手动重跑 | 自动重试 + 截图 |
| 并行执行 | 顺序跑完要很久 | 多进程/多线程并行 |
| 可维护性 | UI 一变全部改 | Page Object 封装，改一处即可 |

---

## 2. pytest 基础

pytest 是 Python 最流行的测试框架，比 unittest 更简洁强大。

### 2.1 安装

```bash
pip install pytest
pip install pytest-html          # HTML 报告
pip install pytest-xdist         # 并行执行
pip install pytest-rerunfailures # 失败重试
pip install allure-pytest        # Allure 报告
```

### 2.2 基本用法

```python
# test_demo.py

def test_addition():
    """测试加法。"""
    assert 1 + 1 == 2

def test_string_contains():
    """测试字符串包含。"""
    assert "hello" in "hello world"

def test_list_length():
    """测试列表长度。"""
    data = [1, 2, 3]
    assert len(data) == 3, f"期望长度 3，实际 {len(data)}"

class TestLogin:
    """登录相关测试。"""

    def test_valid_login(self):
        """有效用户登录。"""
        assert authenticate("admin", "admin123") is True

    def test_invalid_password(self):
        """错误密码登录。"""
        assert authenticate("admin", "wrong") is False
```

```bash
# 运行
pytest test_demo.py -v          # 详细输出
pytest test_demo.py -k "login"  # 只运行包含 "login" 的用例
pytest test_demo.py -x          # 遇到第一个失败就停止
pytest test_demo.py --tb=short  # 简化错误回溯
```

### 2.3 Fixture（核心特性）

Fixture 是 pytest 管理**前置条件和清理操作**的机制，取代 setup/teardown：

```python
import pytest
from selenium import webdriver


@pytest.fixture
def browser():
    """每个测试用例独享一个浏览器实例。"""
    driver = webdriver.Chrome()
    driver.maximize_window()
    yield driver  # yield 之前 = setup，yield 之后 = teardown
    driver.quit()


@pytest.fixture(scope="session")
def logged_in_browser():
    """整个测试会话共享一个已登录的浏览器。"""
    driver = webdriver.Chrome()
    driver.get("https://example.com/login")
    driver.find_element("id", "username").send_keys("admin")
    driver.find_element("id", "password").send_keys("admin123")
    driver.find_element("id", "submit").click()
    yield driver
    driver.quit()


def test_dashboard(logged_in_browser):
    """测试 dashboard 页面（使用已登录浏览器）。"""
    logged_in_browser.get("https://example.com/dashboard")
    assert "Dashboard" in logged_in_browser.title
```

### Fixture Scope（作用域）

| Scope | 说明 | 典型用途 |
|-------|------|----------|
| `function`（默认） | 每个测试函数执行一次 | 独立浏览器实例 |
| `class` | 每个测试类执行一次 | 同一类的测试共享状态 |
| `module` | 每个模块（.py 文件）执行一次 | 模块级资源 |
| `session` | 整个测试会话执行一次 | 数据库连接、登录态 |

### conftest.py（共享 Fixture）

将 Fixture 放在 `conftest.py` 中，同目录及子目录的测试文件自动可用：

```
tests/
├── conftest.py          ← 全局 Fixture（浏览器、Appium 驱动等）
├── web/
│   ├── conftest.py      ← Web 专用 Fixture
│   ├── test_login.py
│   └── test_search.py
└── app/
    ├── conftest.py      ← APP 专用 Fixture
    ├── test_login.py
    └── test_home.py
```

```python
# tests/conftest.py

import pytest
from selenium import webdriver


@pytest.fixture(scope="session")
def web_driver():
    """Web 测试的浏览器驱动。"""
    driver = webdriver.Chrome()
    driver.implicitly_wait(10)
    yield driver
    driver.quit()
```

### 2.4 参数化（数据驱动的基础）

```python
import pytest


@pytest.mark.parametrize("username, password, expected", [
    ("admin", "admin123", True),
    ("admin", "wrong", False),
    ("", "admin123", False),
    ("admin", "", False),
    ("user@test.com", "Test@123", True),
])
def test_login(username: str, password: str, expected: bool):
    """参数化登录测试。"""
    result = authenticate(username, password)
    assert result == expected, f"用户 {username} 登录结果不符预期"
```

### 2.5 标记（Mark）

```python
import pytest


@pytest.mark.smoke
def test_homepage_loads():
    """冒烟测试：首页可加载。"""
    ...

@pytest.mark.regression
def test_search_pagination():
    """回归测试：搜索分页。"""
    ...

@pytest.mark.skip(reason="功能暂未上线")
def test_new_feature():
    ...

@pytest.mark.skipif(sys.platform == "win32", reason="仅 Linux 可运行")
def test_linux_only():
    ...

@pytest.mark.xfail(reason="已知 Bug #1234")
def test_known_bug():
    ...
```

```bash
# 只运行冒烟测试
pytest -m smoke

# 运行冒烟和回归测试
pytest -m "smoke or regression"

# 排除慢测试
pytest -m "not slow"
```

需要在 `pytest.ini` 或 `pyproject.toml` 中注册自定义标记：

```ini
# pytest.ini
[pytest]
markers =
    smoke: 冒烟测试
    regression: 回归测试
    slow: 耗时较长的测试
```

---

## 3. Page Object Model (POM)

POM 是 UI 自动化中**最重要的设计模式**，核心思想：**把页面封装成类，把操作封装成方法**。

### 3.1 为什么需要 POM？

```python
# ❌ 没有 POM：定位器散落在测试代码中
def test_login():
    driver.find_element(By.ID, "username").send_keys("admin")
    driver.find_element(By.ID, "password").send_keys("admin123")
    driver.find_element(By.CSS_SELECTOR, ".btn-login").click()

def test_logout():
    driver.find_element(By.CSS_SELECTOR, ".btn-login").click()  # 登录
    driver.find_element(By.ID, "logout-link").click()

# 问题：如果 "username" 的 ID 改了，需要改所有用到它的测试文件
```

```python
# ✅ 有 POM：定位器集中在 Page 类中
def test_login(login_page):
    login_page.login("admin", "admin123")

def test_logout(login_page, dashboard_page):
    login_page.login("admin", "admin123")
    dashboard_page.logout()

# ID 改了？只改 LoginPage 类即可
```

### 3.2 POM 实现

```python
# pages/base_page.py

from selenium.webdriver.remote.webdriver import WebDriver
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC


class BasePage:
    """所有 Page 的基类，封装通用操作。"""

    def __init__(self, driver: WebDriver, timeout: int = 10):
        self.driver = driver
        self.wait = WebDriverWait(driver, timeout)

    def find(self, locator: tuple):
        """查找元素（自动等待可见）。"""
        return self.wait.until(EC.visibility_of_element_located(locator))

    def find_all(self, locator: tuple) -> list:
        """查找所有匹配元素。"""
        return self.wait.until(EC.presence_of_all_elements_located(locator))

    def click(self, locator: tuple):
        """点击元素（自动等待可点击）。"""
        self.wait.until(EC.element_to_be_clickable(locator)).click()

    def input_text(self, locator: tuple, text: str):
        """清空后输入文本。"""
        element = self.find(locator)
        element.clear()
        element.send_keys(text)

    def get_text(self, locator: tuple) -> str:
        """获取元素文本。"""
        return self.find(locator).text

    def is_visible(self, locator: tuple, timeout: int = 5) -> bool:
        """判断元素是否可见。"""
        try:
            WebDriverWait(self.driver, timeout).until(
                EC.visibility_of_element_located(locator)
            )
            return True
        except Exception:
            return False

    def screenshot(self, name: str = "screenshot"):
        """截图。"""
        self.driver.save_screenshot(f"{name}.png")
```

```python
# pages/login_page.py

from selenium.webdriver.common.by import By
from pages.base_page import BasePage


class LoginPage(BasePage):
    """登录页面。"""

    # 定位器集中定义
    URL = "https://example.com/login"
    USERNAME_INPUT = (By.ID, "username")
    PASSWORD_INPUT = (By.ID, "password")
    LOGIN_BUTTON = (By.CSS_SELECTOR, ".btn-login")
    ERROR_MESSAGE = (By.CSS_SELECTOR, ".error-msg")
    WELCOME_TEXT = (By.ID, "welcome")

    def open(self):
        """打开登录页。"""
        self.driver.get(self.URL)
        return self

    def login(self, username: str, password: str):
        """执行登录操作。"""
        self.input_text(self.USERNAME_INPUT, username)
        self.input_text(self.PASSWORD_INPUT, password)
        self.click(self.LOGIN_BUTTON)
        return self

    def get_error_message(self) -> str:
        """获取错误提示信息。"""
        return self.get_text(self.ERROR_MESSAGE)

    def is_login_successful(self) -> bool:
        """判断是否登录成功。"""
        return self.is_visible(self.WELCOME_TEXT)
```

```python
# pages/dashboard_page.py

from selenium.webdriver.common.by import By
from pages.base_page import BasePage


class DashboardPage(BasePage):
    """仪表盘页面。"""

    USER_MENU = (By.CSS_SELECTOR, ".user-menu")
    LOGOUT_LINK = (By.ID, "logout")
    PAGE_TITLE = (By.TAG_NAME, "h1")

    def get_page_title(self) -> str:
        """获取页面标题。"""
        return self.get_text(self.PAGE_TITLE)

    def logout(self):
        """退出登录。"""
        self.click(self.USER_MENU)
        self.click(self.LOGOUT_LINK)
```

```python
# tests/test_login.py

import pytest
from pages.login_page import LoginPage
from pages.dashboard_page import DashboardPage


@pytest.fixture
def login_page(web_driver):
    """创建登录页面对象。"""
    return LoginPage(web_driver).open()


@pytest.fixture
def dashboard_page(web_driver):
    """创建仪表盘页面对象。"""
    return DashboardPage(web_driver)


class TestLogin:
    """登录功能测试。"""

    def test_valid_login(self, login_page, dashboard_page):
        """有效凭据登录成功。"""
        login_page.login("admin", "admin123")
        assert login_page.is_login_successful()
        assert "Dashboard" in dashboard_page.get_page_title()

    def test_invalid_password(self, login_page):
        """错误密码登录失败。"""
        login_page.login("admin", "wrong_password")
        assert "密码错误" in login_page.get_error_message()

    def test_empty_username(self, login_page):
        """空用户名不能登录。"""
        login_page.login("", "admin123")
        assert "用户名不能为空" in login_page.get_error_message()
```

### 3.3 APP 端的 POM

APP 端的 POM 思路完全一致，只是定位器不同：

```python
# pages/app_login_page.py

from appium.webdriver.common.appiumby import AppiumBy
from pages.base_page import BasePage


class AppLoginPage(BasePage):
    """APP 登录页面。"""

    USERNAME_INPUT = (AppiumBy.ID, "com.example:id/et_username")
    PASSWORD_INPUT = (AppiumBy.ID, "com.example:id/et_password")
    LOGIN_BUTTON = (AppiumBy.ID, "com.example:id/btn_login")
    ERROR_TOAST = (AppiumBy.XPATH, "//android.widget.Toast")

    def login(self, username: str, password: str):
        """APP 登录操作。"""
        self.input_text(self.USERNAME_INPUT, username)
        self.input_text(self.PASSWORD_INPUT, password)
        self.click(self.LOGIN_BUTTON)
        return self
```

---

## 4. 数据驱动测试

将测试数据从代码中分离出来，便于维护和扩展。

### 4.1 CSV 数据驱动

```python
# data/login_data.csv
# username,password,expected,description
# admin,admin123,True,有效登录
# admin,wrong,False,错误密码
# ,admin123,False,空用户名

import csv
import pytest


def load_csv_data(filepath: str) -> list:
    """从 CSV 文件加载测试数据。"""
    data = []
    with open(filepath, "r", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            data.append(row)
    return data


login_data = load_csv_data("data/login_data.csv")


@pytest.mark.parametrize("case", login_data, ids=[d["description"] for d in login_data])
def test_login(login_page, case: dict):
    """数据驱动登录测试。"""
    login_page.login(case["username"], case["password"])
    expected = case["expected"] == "True"
    assert login_page.is_login_successful() == expected
```

### 4.2 YAML 数据驱动

```yaml
# data/login_data.yaml
- username: admin
  password: admin123
  expected: true
  description: 有效登录

- username: admin
  password: wrong
  expected: false
  description: 错误密码

- username: ""
  password: admin123
  expected: false
  description: 空用户名
```

```python
import yaml
import pytest


def load_yaml_data(filepath: str) -> list:
    """从 YAML 文件加载测试数据。"""
    with open(filepath, "r", encoding="utf-8") as f:
        return yaml.safe_load(f)


login_data = load_yaml_data("data/login_data.yaml")


@pytest.mark.parametrize("case", login_data, ids=[d["description"] for d in login_data])
def test_login(login_page, case: dict):
    """YAML 数据驱动登录测试。"""
    login_page.login(case["username"], case["password"])
    assert login_page.is_login_successful() == case["expected"]
```

### 4.3 JSON 数据驱动

```python
import json
import pytest


def load_json_data(filepath: str) -> list:
    """从 JSON 文件加载测试数据。"""
    with open(filepath, "r", encoding="utf-8") as f:
        return json.load(f)
```

---

## 5. 关键字驱动（Keyword Driven）

适合让非编程人员也能"编写"测试用例——用关键字描述操作：

```yaml
# testcases/login_test.yaml
test_name: 用户登录测试
steps:
  - action: open_url
    params: { url: "https://example.com/login" }
  - action: input_text
    params: { locator: "#username", text: "admin" }
  - action: input_text
    params: { locator: "#password", text: "admin123" }
  - action: click
    params: { locator: ".btn-login" }
  - action: assert_text_contains
    params: { locator: "#welcome", text: "欢迎" }
```

```python
# keyword_engine.py

from selenium.webdriver.common.by import By
from selenium.webdriver.remote.webdriver import WebDriver


class KeywordEngine:
    """关键字驱动引擎。"""

    def __init__(self, driver: WebDriver):
        self.driver = driver

    def open_url(self, url: str):
        """打开 URL。"""
        self.driver.get(url)

    def input_text(self, locator: str, text: str):
        """输入文本。"""
        self.driver.find_element(By.CSS_SELECTOR, locator).send_keys(text)

    def click(self, locator: str):
        """点击元素。"""
        self.driver.find_element(By.CSS_SELECTOR, locator).click()

    def assert_text_contains(self, locator: str, text: str):
        """断言元素包含指定文本。"""
        actual = self.driver.find_element(By.CSS_SELECTOR, locator).text
        assert text in actual, f"断言失败: '{text}' not in '{actual}'"

    def execute_step(self, step: dict):
        """执行单个步骤。"""
        action = step["action"]
        params = step.get("params", {})
        method = getattr(self, action)
        method(**params)

    def execute_testcase(self, testcase: dict):
        """执行完整测试用例。"""
        print(f"执行用例: {testcase['test_name']}")
        for step in testcase["steps"]:
            print(f"  → {step['action']}({step.get('params', {})})")
            self.execute_step(step)
        print("  ✅ 用例通过")
```

---

## 6. Allure 测试报告

Allure 是最流行的测试报告框架，生成美观、交互式的 HTML 报告。

### 6.1 安装

```bash
pip install allure-pytest

# 安装 Allure 命令行工具
# Windows: scoop install allure
# macOS: brew install allure
# 或下载：https://github.com/allure-framework/allure2/releases
```

### 6.2 基本使用

```python
import allure
import pytest


@allure.epic("用户管理")
@allure.feature("登录功能")
class TestLogin:

    @allure.story("正常登录")
    @allure.title("使用有效凭据登录成功")
    @allure.severity(allure.severity_level.CRITICAL)
    def test_valid_login(self, login_page):
        """有效凭据登录测试。"""
        with allure.step("输入用户名和密码"):
            login_page.login("admin", "admin123")

        with allure.step("验证登录成功"):
            assert login_page.is_login_successful()

    @allure.story("异常登录")
    @allure.title("错误密码登录失败")
    @allure.severity(allure.severity_level.NORMAL)
    def test_invalid_password(self, login_page):
        """错误密码登录测试。"""
        with allure.step("使用错误密码登录"):
            login_page.login("admin", "wrong")

        with allure.step("验证显示错误提示"):
            error = login_page.get_error_message()
            allure.attach(error, name="错误信息", attachment_type=allure.attachment_type.TEXT)
            assert "密码错误" in error
```

### 6.3 失败自动截图

```python
# conftest.py

import allure
import pytest


@pytest.hookimpl(hookwrapper=True)
def pytest_runtest_makereport(item, call):
    """测试失败时自动截图并附加到 Allure 报告。"""
    outcome = yield
    report = outcome.get_result()

    if report.when == "call" and report.failed:
        driver = item.funcargs.get("web_driver") or item.funcargs.get("browser")
        if driver:
            allure.attach(
                driver.get_screenshot_as_png(),
                name="失败截图",
                attachment_type=allure.attachment_type.PNG,
            )
```

### 6.4 运行和查看报告

```bash
# 运行测试，生成 Allure 数据
pytest tests/ --alluredir=allure-results

# 生成 HTML 报告
allure generate allure-results -o allure-report --clean

# 直接打开报告（启动本地服务）
allure serve allure-results
```

---

## 7. 推荐项目结构

```
automation-project/
├── conftest.py              # 全局 Fixture
├── pytest.ini               # pytest 配置
├── requirements.txt         # 依赖
├── pages/                   # Page Object
│   ├── __init__.py
│   ├── base_page.py         # 基类
│   ├── login_page.py
│   ├── dashboard_page.py
│   └── app/                 # APP 端 Page Object
│       ├── app_login_page.py
│       └── app_home_page.py
├── tests/                   # 测试用例
│   ├── web/
│   │   ├── test_login.py
│   │   └── test_search.py
│   └── app/
│       ├── test_login.py
│       └── test_home.py
├── data/                    # 测试数据
│   ├── login_data.yaml
│   └── search_data.csv
├── utils/                   # 工具函数
│   ├── logger.py            # 日志
│   ├── config.py            # 配置读取
│   └── helpers.py           # 通用辅助
├── config/                  # 配置文件
│   ├── config.yaml          # 环境配置
│   └── caps.yaml            # Appium Capabilities
├── allure-results/          # Allure 报告数据
└── screenshots/             # 截图
```

### pytest.ini 配置示例

```ini
[pytest]
testpaths = tests
addopts = -v --tb=short --strict-markers
markers =
    smoke: 冒烟测试
    regression: 回归测试
    slow: 耗时测试
    web: Web 端测试
    app: APP 端测试
```

---

## 8. 实战练习

### 练习 1：搭建项目骨架

按照推荐的项目结构，创建一个空的自动化项目，包含：
- `conftest.py`（浏览器 Fixture）
- `BasePage` 基类
- 一个 `LoginPage`
- 一个 `test_login.py`

### 练习 2：数据驱动

用 YAML 或 CSV 文件存储 5 组登录数据，用 `@pytest.mark.parametrize` 驱动测试。

### 练习 3：Allure 报告

给练习 2 的用例添加 Allure 装饰器（epic/feature/story/step），生成报告查看效果。

---

> **上一篇**：[03-app-tools.md](./03-app-tools.md) — APP 自动化工具篇
> **下一篇**：[05-ci-cd.md](./05-ci-cd.md) — CI/CD 与持续测试篇
