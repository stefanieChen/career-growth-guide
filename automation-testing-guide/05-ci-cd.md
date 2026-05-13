# 第五篇：CI/CD 与持续测试

> 将自动化测试集成到持续集成/持续交付流水线，实现代码提交后自动触发测试。

---

## 1. 为什么需要 CI/CD 集成？

手动运行自动化测试 → 容易忘记、不及时、不规范。

| 手动执行 | CI/CD 集成 |
|---------|-----------|
| 有人记得才跑 | 代码提交自动触发 |
| 本地环境差异 | 统一的运行环境 |
| 结果靠截图/口述 | 自动生成报告并通知 |
| 只在发布前跑 | 每次提交都验证 |
| 串行执行 | 并行加速 |

### CI/CD 中自动化测试的位置

```
代码提交 → 构建 → 单元测试 → 接口测试 → UI 自动化测试 → 部署 → 冒烟测试
           │                                    ↑
           └── 任何一步失败 → 阻断流水线 → 通知团队
```

---

## 2. GitHub Actions

GitHub 原生 CI/CD，配置简单，免费额度充足。

### 2.1 Web 自动化测试 Workflow

```yaml
# .github/workflows/web-tests.yml

name: Web UI Tests

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]
  # 定时运行（每天凌晨 2 点）
  schedule:
    - cron: '0 18 * * *'  # UTC 18:00 = 北京时间 02:00

jobs:
  web-tests:
    runs-on: ubuntu-latest
    timeout-minutes: 30

    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Setup Python
        uses: actions/setup-python@v5
        with:
          python-version: '3.11'
          cache: 'pip'

      - name: Install dependencies
        run: |
          pip install -r requirements.txt

      - name: Install Playwright browsers
        run: playwright install --with-deps chromium

      - name: Run Web tests
        run: |
          pytest tests/web/ \
            --alluredir=allure-results \
            -v \
            --tb=short \
            -n auto \
            --reruns 2 \
            --reruns-delay 3

      - name: Upload Allure results
        if: always()
        uses: actions/upload-artifact@v4
        with:
          name: allure-results
          path: allure-results/

      - name: Generate Allure Report
        if: always()
        uses: simple-elf/allure-report-action@v1.7
        with:
          allure_results: allure-results

      - name: Publish Allure Report to GitHub Pages
        if: always()
        uses: peaceiris/actions-gh-pages@v4
        with:
          github_token: ${{ secrets.GITHUB_TOKEN }}
          publish_dir: allure-history
```

### 2.2 APP 自动化测试 Workflow（Android）

```yaml
# .github/workflows/app-tests.yml

name: Android UI Tests

on:
  push:
    branches: [main]

jobs:
  android-tests:
    runs-on: ubuntu-latest
    timeout-minutes: 45

    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Setup Java
        uses: actions/setup-java@v4
        with:
          distribution: 'temurin'
          java-version: '17'

      - name: Setup Python
        uses: actions/setup-python@v5
        with:
          python-version: '3.11'

      - name: Install Python dependencies
        run: pip install -r requirements.txt

      - name: Setup Node.js (for Appium)
        uses: actions/setup-node@v4
        with:
          node-version: '20'

      - name: Install Appium
        run: |
          npm install -g appium
          appium driver install uiautomator2

      - name: Enable KVM (for Android emulator)
        run: |
          echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm4all.rules
          sudo udevadm control --reload-rules
          sudo udevadm trigger --name-match=kvm

      - name: Run Android tests
        uses: reactivecircus/android-emulator-runner@v2
        with:
          api-level: 33
          arch: x86_64
          script: |
            appium &
            sleep 10
            pytest tests/app/ \
              --alluredir=allure-results \
              -v \
              --tb=short

      - name: Upload test results
        if: always()
        uses: actions/upload-artifact@v4
        with:
          name: allure-results
          path: allure-results/
```

---

## 3. Jenkins

企业级 CI/CD 首选，灵活度最高。

### 3.1 Jenkinsfile（Pipeline as Code）

```groovy
// Jenkinsfile

pipeline {
    agent any

    environment {
        PYTHON_HOME = tool name: 'Python-3.11', type: 'org.jenkinsci.plugins.pyenv.PythonInstallation'
        PATH = "${PYTHON_HOME}/bin:${env.PATH}"
    }

    parameters {
        choice(
            name: 'TEST_TYPE',
            choices: ['smoke', 'regression', 'all'],
            description: '选择测试类型'
        )
        choice(
            name: 'BROWSER',
            choices: ['chrome', 'firefox', 'edge'],
            description: '选择浏览器'
        )
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Setup') {
            steps {
                sh '''
                    python -m venv venv
                    . venv/bin/activate
                    pip install -r requirements.txt
                '''
            }
        }

        stage('Run Tests') {
            steps {
                sh """
                    . venv/bin/activate
                    pytest tests/ \
                        -m "${params.TEST_TYPE == 'all' ? '' : params.TEST_TYPE}" \
                        --browser=${params.BROWSER} \
                        --alluredir=allure-results \
                        -v \
                        -n 4 \
                        --reruns 2
                """
            }
        }

        stage('Report') {
            steps {
                allure includeProperties: false,
                       results: [[path: 'allure-results']]
            }
        }
    }

    post {
        always {
            archiveArtifacts artifacts: 'screenshots/**', allowEmptyArchive: true
        }
        failure {
            // 发送邮件或钉钉/飞书通知
            emailext(
                subject: "❌ UI 测试失败 - ${env.JOB_NAME} #${env.BUILD_NUMBER}",
                body: """
                    测试类型: ${params.TEST_TYPE}
                    浏览器: ${params.BROWSER}
                    报告: ${env.BUILD_URL}allure/
                """,
                to: 'team@example.com'
            )
        }
        success {
            echo '✅ 所有测试通过'
        }
    }
}
```

### 3.2 Jenkins 触发方式

| 触发方式 | 配置 | 场景 |
|---------|------|------|
| 代码提交触发 | Webhook / Poll SCM | 每次 Push 后自动测试 |
| 定时触发 | `cron('0 2 * * *')` | 每日凌晨回归测试 |
| 手动触发 | 参数化构建 | 指定环境/浏览器运行 |
| 上游触发 | Build after other projects | 部署完成后触发冒烟测试 |
| API 触发 | Remote trigger | 外部系统调用 |

---

## 4. Docker 化测试环境

用 Docker 消除 "在我机器上能跑" 的问题。

### 4.1 Dockerfile

```dockerfile
# Dockerfile

FROM python:3.11-slim

# 安装 Chrome
RUN apt-get update && apt-get install -y \
    wget gnupg2 \
    && wget -q -O - https://dl.google.com/linux/linux_signing_key.pub | apt-key add - \
    && echo "deb [arch=amd64] http://dl.google.com/linux/chrome/deb/ stable main" > /etc/apt/sources.list.d/google-chrome.list \
    && apt-get update \
    && apt-get install -y google-chrome-stable \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# 安装 Playwright 浏览器（如果使用 Playwright）
# RUN playwright install --with-deps chromium

COPY . .

# 默认运行冒烟测试
CMD ["pytest", "tests/", "-m", "smoke", "--headless", "-v", "--alluredir=allure-results"]
```

### 4.2 Docker Compose（完整测试环境）

```yaml
# docker-compose.yml

version: '3.8'

services:
  # Selenium Grid Hub
  selenium-hub:
    image: selenium/hub:4.18
    ports:
      - "4442:4442"
      - "4443:4443"
      - "4444:4444"

  # Chrome 节点
  chrome-node:
    image: selenium/node-chrome:4.18
    depends_on:
      - selenium-hub
    environment:
      - SE_EVENT_BUS_HOST=selenium-hub
      - SE_EVENT_BUS_PUBLISH_PORT=4442
      - SE_EVENT_BUS_SUBSCRIBE_PORT=4443
      - SE_NODE_MAX_SESSIONS=4
    shm_size: '2gb'

  # Firefox 节点
  firefox-node:
    image: selenium/node-firefox:4.18
    depends_on:
      - selenium-hub
    environment:
      - SE_EVENT_BUS_HOST=selenium-hub
      - SE_EVENT_BUS_PUBLISH_PORT=4442
      - SE_EVENT_BUS_SUBSCRIBE_PORT=4443
      - SE_NODE_MAX_SESSIONS=4
    shm_size: '2gb'

  # 测试执行器
  test-runner:
    build: .
    depends_on:
      - selenium-hub
      - chrome-node
    environment:
      - SELENIUM_HUB_URL=http://selenium-hub:4444/wd/hub
    volumes:
      - ./allure-results:/app/allure-results
    command: >
      pytest tests/web/
      --remote-url=http://selenium-hub:4444/wd/hub
      --alluredir=allure-results
      -v -n 4
```

```bash
# 启动测试环境并运行
docker-compose up --build --abort-on-container-exit

# 清理
docker-compose down
```

---

## 5. Selenium Grid（分布式执行）

### 5.1 架构

```
                    ┌──────────────┐
                    │  Selenium    │
                    │    Hub       │
                    │ (调度中心)    │
                    └──────┬───────┘
                           │
            ┌──────────────┼──────────────┐
            ↓              ↓              ↓
     ┌──────────┐   ┌──────────┐   ┌──────────┐
     │ Chrome   │   │ Firefox  │   │ Edge     │
     │ Node     │   │ Node     │   │ Node     │
     │ (实例x4) │   │ (实例x4) │   │ (实例x2) │
     └──────────┘   └──────────┘   └──────────┘
```

### 5.2 连接 Grid 运行测试

```python
from selenium import webdriver
from selenium.webdriver.chrome.options import Options


def create_remote_driver(browser: str = "chrome", hub_url: str = "http://localhost:4444/wd/hub"):
    """创建连接 Selenium Grid 的远程 WebDriver。"""
    if browser == "chrome":
        options = webdriver.ChromeOptions()
    elif browser == "firefox":
        options = webdriver.FirefoxOptions()
    elif browser == "edge":
        options = webdriver.EdgeOptions()
    else:
        raise ValueError(f"不支持的浏览器: {browser}")

    options.add_argument("--headless")
    options.add_argument("--no-sandbox")

    driver = webdriver.Remote(
        command_executor=hub_url,
        options=options,
    )
    return driver
```

### conftest.py 中根据参数切换本地/远程

```python
# conftest.py

import pytest
from selenium import webdriver


def pytest_addoption(parser):
    """添加命令行参数。"""
    parser.addoption("--browser", default="chrome", help="浏览器类型")
    parser.addoption("--remote-url", default=None, help="Selenium Grid URL")
    parser.addoption("--headless", action="store_true", help="无头模式")


@pytest.fixture(scope="session")
def web_driver(request):
    """根据参数创建本地或远程 WebDriver。"""
    browser = request.config.getoption("--browser")
    remote_url = request.config.getoption("--remote-url")
    headless = request.config.getoption("--headless")

    if browser == "chrome":
        options = webdriver.ChromeOptions()
    elif browser == "firefox":
        options = webdriver.FirefoxOptions()
    else:
        options = webdriver.ChromeOptions()

    if headless:
        options.add_argument("--headless")
    options.add_argument("--no-sandbox")
    options.add_argument("--window-size=1920,1080")

    if remote_url:
        driver = webdriver.Remote(command_executor=remote_url, options=options)
    else:
        if browser == "chrome":
            driver = webdriver.Chrome(options=options)
        elif browser == "firefox":
            driver = webdriver.Firefox(options=options)
        else:
            driver = webdriver.Chrome(options=options)

    driver.implicitly_wait(10)
    yield driver
    driver.quit()
```

```bash
# 本地 Chrome 运行
pytest tests/web/ --browser=chrome

# 远程 Grid + Firefox + 无头模式
pytest tests/web/ --browser=firefox --remote-url=http://grid:4444/wd/hub --headless
```

---

## 6. 并行执行（pytest-xdist）

```bash
# 安装
pip install pytest-xdist

# 按 CPU 核心数自动并行
pytest tests/ -n auto

# 指定并行数
pytest tests/ -n 4

# 按文件分发（每个 worker 跑不同文件）
pytest tests/ -n 4 --dist=loadfile
```

### 并行测试注意事项

| 问题 | 解决方案 |
|------|---------|
| 测试间数据冲突 | 每个用例使用独立测试数据 |
| 共享浏览器实例 | 每个 worker 独立浏览器（`scope="session"` + `worker_id`） |
| 数据库状态 | 事务回滚或独立测试库 |
| 文件冲突 | 输出文件名包含 worker_id |

```python
# conftest.py — 并行时每个 worker 独立浏览器

@pytest.fixture(scope="session")
def web_driver(request, tmp_path_factory, worker_id):
    """每个 xdist worker 独享浏览器实例。"""
    options = webdriver.ChromeOptions()
    options.add_argument("--headless")

    # 为每个 worker 设置独立的用户数据目录，避免冲突
    if worker_id != "master":
        user_data_dir = tmp_path_factory.mktemp(f"chrome-{worker_id}")
        options.add_argument(f"--user-data-dir={user_data_dir}")

    driver = webdriver.Chrome(options=options)
    yield driver
    driver.quit()
```

---

## 7. 失败重试

UI 测试不稳定（flaky）是常态，合理的重试策略很重要：

```bash
# 安装
pip install pytest-rerunfailures

# 失败重试 2 次，每次间隔 3 秒
pytest tests/ --reruns 2 --reruns-delay 3

# 只重试特定标记的用例
pytest tests/ --reruns 2 -m "not stable"
```

```python
# 在单个用例上标记重试
import pytest

@pytest.mark.flaky(reruns=3, reruns_delay=2)
def test_unstable_feature():
    """这个测试可能不稳定，最多重试 3 次。"""
    ...
```

---

## 8. 测试结果通知

### 8.1 钉钉/飞书 Webhook 通知

```python
# utils/notify.py

import json
import urllib.request


def send_dingtalk_notification(webhook_url: str, title: str, text: str):
    """发送钉钉群消息通知。"""
    data = {
        "msgtype": "markdown",
        "markdown": {
            "title": title,
            "text": text,
        },
    }
    req = urllib.request.Request(
        webhook_url,
        data=json.dumps(data).encode("utf-8"),
        headers={"Content-Type": "application/json"},
    )
    urllib.request.urlopen(req)


def send_feishu_notification(webhook_url: str, title: str, content: str):
    """发送飞书群消息通知。"""
    data = {
        "msg_type": "interactive",
        "card": {
            "header": {"title": {"tag": "plain_text", "content": title}},
            "elements": [
                {"tag": "div", "text": {"tag": "lark_md", "content": content}},
            ],
        },
    }
    req = urllib.request.Request(
        webhook_url,
        data=json.dumps(data).encode("utf-8"),
        headers={"Content-Type": "application/json"},
    )
    urllib.request.urlopen(req)
```

### 8.2 pytest 结束后自动通知

```python
# conftest.py

def pytest_terminal_summary(terminalreporter, exitstatus, config):
    """测试结束后发送通知。"""
    passed = len(terminalreporter.stats.get("passed", []))
    failed = len(terminalreporter.stats.get("failed", []))
    error = len(terminalreporter.stats.get("error", []))
    skipped = len(terminalreporter.stats.get("skipped", []))

    status_emoji = "✅" if exitstatus == 0 else "❌"
    summary = f"""
{status_emoji} **UI 自动化测试报告**

- 通过: {passed}
- 失败: {failed}
- 错误: {error}
- 跳过: {skipped}
- 总计: {passed + failed + error + skipped}
    """.strip()

    webhook = config.getoption("--notify-webhook", default=None)
    if webhook:
        from utils.notify import send_dingtalk_notification
        send_dingtalk_notification(webhook, "UI 测试结果", summary)
```

---

## 9. 最佳实践总结

| 实践 | 说明 |
|------|------|
| **代码即配置** | Jenkinsfile / GitHub Actions YAML 纳入版本控制 |
| **环境隔离** | Docker 容器 or 独立 Grid 节点 |
| **无头模式** | CI 环境使用 headless，节省资源 |
| **失败重试** | 2~3 次重试，避免 flaky 误报 |
| **并行执行** | pytest-xdist 加速，注意数据隔离 |
| **及时通知** | 失败立即通知，不要等人查 |
| **报告可视化** | Allure 报告，失败自动截图 |
| **定时回归** | 每日/每次部署后自动跑回归 |
| **门禁策略** | 冒烟测试不过 → 阻断发布 |

---

## 10. 实战练习

### 练习 1：GitHub Actions

给你的自动化项目配置 GitHub Actions，实现 Push 后自动运行 Web 测试。

### 练习 2：Docker 化

用 Docker Compose 搭建 Selenium Grid（1 Hub + 2 Chrome 节点），并连接运行测试。

### 练习 3：并行 + 通知

配置 pytest-xdist 4 进程并行运行，测试结束后发送钉钉/飞书通知。

---

> **上一篇**：[04-frameworks.md](./04-frameworks.md) — 测试框架与工程化篇
> **下一篇**：[06-advanced.md](./06-advanced.md) — 进阶实战篇
