# 第三篇：APP 自动化测试工具

> 以 Appium + Python 为核心，介绍移动端自动化测试的架构、环境搭建、元素定位与常用操作。

---

## 1. 移动端自动化工具全景

| 工具 | 支持平台 | 语言 | 特点 |
|------|---------|------|------|
| **Appium** | Android + iOS | Python/Java/JS/Ruby/C# | 跨平台，基于 WebDriver 协议，生态最完整 |
| UIAutomator2 | 仅 Android | Java（原生） | Google 官方，Appium Android 底层驱动 |
| XCUITest | 仅 iOS | Swift/ObjC（原生） | Apple 官方，Appium iOS 底层驱动 |
| Espresso | 仅 Android | Java/Kotlin | 白盒测试，需嵌入 APP 代码 |
| Detox | React Native | JavaScript | React Native 专用 |
| Airtest | Android + iOS | Python | 网易出品，基于图像识别 + poco |

### 为什么选 Appium？

- **跨平台**：一套 Python 代码可测 Android 和 iOS
- **不侵入 APP**：不需要修改被测应用源码
- **WebDriver 协议**：与 Selenium 一脉相承，学习成本低
- **社区活跃**：最广泛使用的移动端自动化框架

---

## 2. Appium 架构原理

```
Python 测试脚本
    ↓ (HTTP/JSON Wire Protocol)
Appium Server (Node.js)
    ↓ (根据平台分发)
    ├── Android: UIAutomator2 Driver → ADB → 设备/模拟器
    └── iOS:     XCUITest Driver → WebDriverAgent → 设备/模拟器
```

### 核心组件

- **Appium Server**：中间层，接收客户端请求并转发给对应平台的驱动
- **Appium Client**：各语言的客户端库（python-client）
- **UIAutomator2**：Android 自动化引擎（Google 提供）
- **XCUITest / WebDriverAgent**：iOS 自动化引擎（Apple 提供 + Facebook 封装）
- **ADB (Android Debug Bridge)**：Android 设备调试桥
- **Xcode**：iOS 开发 & 调试工具（仅 macOS）

### Appium 2.0 变化

Appium 2.0 采用了**插件化架构**：
- 驱动（Driver）和插件（Plugin）需要单独安装
- 不再内置任何驱动
- 命令：`appium driver install uiautomator2`

---

## 3. 环境搭建

### 3.1 通用环境

```bash
# 安装 Node.js（Appium Server 依赖）
# 下载地址：https://nodejs.org/

# 安装 Appium 2.x
npm install -g appium

# 安装驱动
appium driver install uiautomator2   # Android
appium driver install xcuitest       # iOS（需 macOS）

# 安装 Python 客户端
pip install Appium-Python-Client

# 启动 Appium Server
appium
# 默认监听 http://127.0.0.1:4723
```

### 3.2 Android 环境

```bash
# 1. 安装 JDK 8+
# 设置环境变量 JAVA_HOME

# 2. 安装 Android SDK
# 推荐通过 Android Studio 安装
# 设置环境变量：
#   ANDROID_HOME = C:\Users\<user>\AppData\Local\Android\Sdk  (Windows)
#   ANDROID_HOME = ~/Library/Android/sdk  (macOS)
# PATH 中添加：
#   $ANDROID_HOME/platform-tools  (adb)
#   $ANDROID_HOME/tools

# 3. 创建 AVD（Android Virtual Device）或连接真机
# Android Studio → AVD Manager → 创建模拟器

# 4. 验证
adb devices                  # 列出连接的设备
adb shell getprop ro.build.version.release  # 获取 Android 版本
```

### 3.3 iOS 环境（仅 macOS）

```bash
# 1. 安装 Xcode（App Store）
xcode-select --install

# 2. 安装 Carthage（WebDriverAgent 依赖）
brew install carthage

# 3. 安装 ios-deploy
npm install -g ios-deploy

# 4. 配置 WebDriverAgent
# Appium 会自动处理，但真机需要 Apple Developer 证书
```

### 3.4 环境检查工具

```bash
# 安装 appium-doctor（检查环境是否完备）
npm install -g appium-doctor

appium-doctor --android    # 检查 Android 环境
appium-doctor --ios        # 检查 iOS 环境
```

---

## 4. Desired Capabilities（期望能力）

启动 Appium 测试时，需要通过 Capabilities 告诉 Appium 你要测什么：

### Android 示例

```python
from appium import webdriver
from appium.options import UiAutomator2Options

options = UiAutomator2Options()
options.platform_name = "Android"
options.device_name = "emulator-5554"       # adb devices 显示的设备名
options.app = "/path/to/app.apk"            # APK 路径（首次安装）
# 或者测试已安装的 APP：
# options.app_package = "com.example.myapp"
# options.app_activity = ".MainActivity"
options.automation_name = "UiAutomator2"
options.no_reset = True                      # 不重置 APP 数据
options.language = "zh"
options.locale = "CN"

driver = webdriver.Remote(
    command_executor="http://127.0.0.1:4723",
    options=options
)
```

### iOS 示例

```python
from appium import webdriver
from appium.options import XCUITestOptions

options = XCUITestOptions()
options.platform_name = "iOS"
options.device_name = "iPhone 15 Pro"
options.platform_version = "17.0"
options.app = "/path/to/app.ipa"             # 或 .app（模拟器）
options.automation_name = "XCUITest"
options.no_reset = True

driver = webdriver.Remote(
    command_executor="http://127.0.0.1:4723",
    options=options
)
```

### 常用 Capabilities 参数

| 参数 | 说明 | 示例 |
|------|------|------|
| `platform_name` | 平台 | `Android` / `iOS` |
| `device_name` | 设备名 | `emulator-5554` / `iPhone 15 Pro` |
| `app` | APP 路径 | `/path/to/app.apk` |
| `app_package` | Android 包名 | `com.example.app` |
| `app_activity` | Android 入口 Activity | `.MainActivity` |
| `automation_name` | 自动化引擎 | `UiAutomator2` / `XCUITest` |
| `no_reset` | 不重置 APP | `True` / `False` |
| `full_reset` | 完全重置（卸载重装） | `True` / `False` |
| `new_command_timeout` | 命令超时（秒） | `300` |

---

## 5. 元素定位

### 5.1 元素查看工具

**必备工具**——先定位再操作：

| 工具 | 平台 | 说明 |
|------|------|------|
| **Appium Inspector** | 通用 | Appium 官方 GUI 工具，功能最全 |
| **uiautomatorviewer** | Android | Android SDK 自带，轻量 |
| **Android Studio Layout Inspector** | Android | 实时查看布局 |
| **Xcode Accessibility Inspector** | iOS | 查看 iOS 元素属性 |

### 5.2 定位策略

```python
from appium.webdriver.common.appiumby import AppiumBy

# === Android 常用定位 ===

# ID 定位（resource-id，推荐）
driver.find_element(AppiumBy.ID, "com.example:id/login_button")

# Accessibility ID（content-desc，跨平台推荐）
driver.find_element(AppiumBy.ACCESSIBILITY_ID, "登录按钮")

# XPath（灵活但较慢）
driver.find_element(AppiumBy.XPATH, '//android.widget.Button[@text="登录"]')
driver.find_element(AppiumBy.XPATH, '//android.widget.EditText[@resource-id="com.example:id/username"]')

# Class Name
driver.find_element(AppiumBy.CLASS_NAME, "android.widget.Button")

# UIAutomator 定位（Android 专属，强大高效）
driver.find_element(AppiumBy.ANDROID_UIAUTOMATOR,
    'new UiSelector().text("登录")')
driver.find_element(AppiumBy.ANDROID_UIAUTOMATOR,
    'new UiSelector().resourceId("com.example:id/btn").className("android.widget.Button")')
driver.find_element(AppiumBy.ANDROID_UIAUTOMATOR,
    'new UiScrollable(new UiSelector().scrollable(true)).scrollIntoView(new UiSelector().text("目标元素"))')

# === iOS 常用定位 ===

# Accessibility ID（推荐）
driver.find_element(AppiumBy.ACCESSIBILITY_ID, "loginButton")

# iOS Predicate String（iOS 专属，高效）
driver.find_element(AppiumBy.IOS_PREDICATE, 'name == "登录" AND type == "XCUIElementTypeButton"')
driver.find_element(AppiumBy.IOS_PREDICATE, 'label CONTAINS "确认"')

# iOS Class Chain（iOS 专属，类似 XPath）
driver.find_element(AppiumBy.IOS_CLASS_CHAIN, '**/XCUIElementTypeButton[`name == "登录"`]')
```

### 5.3 定位优先级建议

```
跨平台项目：Accessibility ID > ID > XPath
Android：   ID > UIAutomator > Accessibility ID > XPath
iOS：       Accessibility ID > iOS Predicate > iOS Class Chain > XPath
```

> 💡 **关键建议**：和开发沟通，给关键元素添加 `content-desc`（Android）或 `accessibilityIdentifier`（iOS），这是最稳定的定位方式。

---

## 6. 常用操作

### 6.1 基础操作

```python
# 点击
driver.find_element(AppiumBy.ID, "com.example:id/btn").click()

# 输入
element = driver.find_element(AppiumBy.ID, "com.example:id/input")
element.clear()
element.send_keys("hello")

# 获取文本
text = driver.find_element(AppiumBy.ID, "com.example:id/label").text

# 获取属性
attr = driver.find_element(AppiumBy.ID, "com.example:id/checkbox").get_attribute("checked")
```

### 6.2 手势操作（Appium 2.0 W3C Actions）

```python
from selenium.webdriver.common.action_chains import ActionChains
from selenium.webdriver.common.actions import interaction
from selenium.webdriver.common.actions.action_builder import ActionBuilder
from selenium.webdriver.common.actions.pointer_input import PointerInput

# 滑动（从坐标 A 滑到坐标 B）
def swipe(driver, start_x: int, start_y: int, end_x: int, end_y: int, duration_ms: int = 800):
    """执行滑动操作。"""
    actions = ActionChains(driver)
    finger = PointerInput(interaction.POINTER_TOUCH, "finger")
    actions.w3c_actions = ActionBuilder(driver, mouse=finger)
    actions.w3c_actions.pointer_action.move_to_location(start_x, start_y)
    actions.w3c_actions.pointer_action.pointer_down()
    actions.w3c_actions.pointer_action.pause(duration_ms / 1000)
    actions.w3c_actions.pointer_action.move_to_location(end_x, end_y)
    actions.w3c_actions.pointer_action.release()
    actions.perform()

# 获取屏幕尺寸
size = driver.get_window_size()
width, height = size["width"], size["height"]

# 上滑（模拟向上翻页）
swipe(driver, width // 2, height * 3 // 4, width // 2, height // 4)

# 下滑
swipe(driver, width // 2, height // 4, width // 2, height * 3 // 4)

# 左滑
swipe(driver, width * 3 // 4, height // 2, width // 4, height // 2)

# 长按
def long_press(driver, element, duration_ms: int = 2000):
    """长按元素。"""
    actions = ActionChains(driver)
    finger = PointerInput(interaction.POINTER_TOUCH, "finger")
    actions.w3c_actions = ActionBuilder(driver, mouse=finger)
    location = element.location
    actions.w3c_actions.pointer_action.move_to_location(location["x"], location["y"])
    actions.w3c_actions.pointer_action.pointer_down()
    actions.w3c_actions.pointer_action.pause(duration_ms / 1000)
    actions.w3c_actions.pointer_action.release()
    actions.perform()
```

### 6.3 APP 生命周期操作

```python
# 切到后台再恢复（测试后台切换）
driver.background_app(5)  # 后台 5 秒

# 获取当前 Activity / Package（Android）
current_activity = driver.current_activity
current_package = driver.current_package

# 启动其他 APP
driver.activate_app("com.android.settings")

# 关闭 APP
driver.terminate_app("com.example.myapp")

# 安装 / 卸载
driver.install_app("/path/to/app.apk")
driver.remove_app("com.example.myapp")

# 检查 APP 是否已安装
is_installed = driver.is_app_installed("com.example.myapp")
```

### 6.4 其他常用操作

```python
# 截图
driver.save_screenshot("app_screenshot.png")

# 获取页面源码（用于调试定位问题）
page_source = driver.page_source

# 按键操作（Android）
from appium.webdriver.extensions.android.nativekey import AndroidKey
driver.press_keycode(AndroidKey.BACK)     # 返回键
driver.press_keycode(AndroidKey.HOME)     # Home 键
driver.press_keycode(AndroidKey.ENTER)    # 回车键

# 处理系统权限弹窗（Android）
# 方法1：Capabilities 中设置自动授权
# options.auto_grant_permissions = True

# 方法2：手动处理
try:
    allow_btn = driver.find_element(AppiumBy.ID, "com.android.permissioncontroller:id/permission_allow_button")
    allow_btn.click()
except Exception:
    pass  # 没有弹窗就跳过

# 通知栏操作（Android）
driver.open_notifications()
```

---

## 7. 等待机制

与 Web 自动化类似，APP 自动化同样需要等待：

```python
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC
from appium.webdriver.common.appiumby import AppiumBy

# 显式等待（推荐）
wait = WebDriverWait(driver, 15)

# 等待元素出现
element = wait.until(
    EC.presence_of_element_located((AppiumBy.ID, "com.example:id/result"))
)

# 等待元素可点击
button = wait.until(
    EC.element_to_be_clickable((AppiumBy.ACCESSIBILITY_ID, "提交"))
)

# 自定义等待条件
def element_has_text(locator, text):
    """等待元素包含指定文本。"""
    def _predicate(driver):
        try:
            el = driver.find_element(*locator)
            return text in el.text
        except Exception:
            return False
    return _predicate

wait.until(element_has_text((AppiumBy.ID, "com.example:id/status"), "成功"))
```

---

## 8. 第一个完整 APP 测试示例

```python
"""
示例：测试 Android 计算器 APP 的基本加法运算。
设备：Android 模拟器
APP：系统自带计算器
"""
import pytest
from appium import webdriver
from appium.options import UiAutomator2Options
from appium.webdriver.common.appiumby import AppiumBy
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC


@pytest.fixture
def driver():
    """初始化 Appium 驱动。"""
    options = UiAutomator2Options()
    options.platform_name = "Android"
    options.device_name = "emulator-5554"
    options.app_package = "com.google.android.calculator"
    options.app_activity = "com.android.calculator2.Calculator"
    options.automation_name = "UiAutomator2"
    options.no_reset = True

    drv = webdriver.Remote("http://127.0.0.1:4723", options=options)
    drv.implicitly_wait(10)
    yield drv
    drv.quit()


def test_addition(driver):
    """测试 2 + 3 = 5。"""
    # 点击数字和运算符
    driver.find_element(AppiumBy.ID, "com.google.android.calculator:id/digit_2").click()
    driver.find_element(AppiumBy.ID, "com.google.android.calculator:id/op_add").click()
    driver.find_element(AppiumBy.ID, "com.google.android.calculator:id/digit_3").click()
    driver.find_element(AppiumBy.ID, "com.google.android.calculator:id/eq").click()

    # 等待结果显示
    wait = WebDriverWait(driver, 5)
    result_element = wait.until(
        EC.presence_of_element_located(
            (AppiumBy.ID, "com.google.android.calculator:id/result_final")
        )
    )

    # 断言
    assert result_element.text == "5", f"计算结果错误: {result_element.text}"


def test_clear(driver):
    """测试清除功能。"""
    driver.find_element(AppiumBy.ID, "com.google.android.calculator:id/digit_9").click()
    driver.find_element(AppiumBy.ID, "com.google.android.calculator:id/clr").click()

    # 验证显示区域已清空
    formula = driver.find_element(AppiumBy.ID, "com.google.android.calculator:id/formula")
    assert formula.text == "" or formula.text == "0"
```

---

## 9. Android vs iOS 测试差异总结

| 维度 | Android | iOS |
|------|---------|-----|
| 开发环境 | Windows/Mac/Linux 均可 | 仅 macOS（需 Xcode） |
| 设备连接 | ADB | Xcode / libimobiledevice |
| 定位推荐 | ID / UIAutomator | Accessibility ID / Predicate |
| 权限处理 | `auto_grant_permissions` | 需手动处理或 Capabilities 配置 |
| WebView | `ChromeDriver` | Safari 远程调试 |
| 推送通知 | 可通过 ADB 模拟 | 真机才有推送 |
| 调试 | ADB logcat | Xcode Console |

---

## 10. 实战练习

### 练习 1：环境搭建

1. 安装 Appium 2.x + UiAutomator2 驱动
2. 安装 Android Studio 并创建一个 AVD
3. 用 `appium-doctor --android` 检查环境
4. 启动 Appium Server，用 Appium Inspector 连接模拟器

### 练习 2：基础操作

1. 用 Appium 打开系统设置 APP
2. 滑动查找 "关于手机" 选项
3. 点击进入，获取 Android 版本号
4. 截图保存

### 练习 3：元素定位练习

使用 Appium Inspector 查看任意 APP 的元素树，练习用不同方式定位同一个元素：
- ID
- Accessibility ID
- XPath
- UIAutomator

---

> **上一篇**：[02-web-tools.md](./02-web-tools.md) — Web 自动化工具篇
> **下一篇**：[04-frameworks.md](./04-frameworks.md) — 测试框架与工程化篇
