# YZ记账本

本地优先的 Android 个人记账应用（Flutter）。数据全部保存在本机 `getApplicationDocumentsDirectory()/ledger_data.json`，不登录、不上传；只有「检查更新」会访问下方 Release 地址。

## 下载与安装

- 最新正式版：[Releases](https://github.com/zyyjxy/yz-ledger/releases/latest)（下载 `YZLedger-<版本>-arm64.apk`）
- 系统要求：Android 7.0+（minSdk 24），arm64-v8a
- 装好后在 **设置 → 检查更新** 里可以直接检查新版本并完成下载、安装

## 功能

- **明细**：按月查看、按日分组，每天显示「出/入」小计；顶部可按类型、类别、资金账户筛选并切换月份；点某笔进入「账单详情」，可编辑、删除、切换「不计收支」、查看图片。
- **记一笔**：支出/入账分段、金额、账户选择、5 列分类网格 + 子分类条、日期时间、备注（不限字数）、图片（最多 6 张，可预览）、「不计收支」开关、自绘数字键盘。
- **统计**：支出/入账切换，左右滑动翻上/下月；总额大数字 + 笔数/日均；环形图 + 分类占比；近 6 个月柱状图；资金账户本月实际流水；补充信息（最大一笔、最大一类、不计收支）。
- **资产**：净资产 = 总资产 − 总负债；资金账户（余额 = 期初 + 入账 − 支出，不计收支的记录同样改变余额）、负债账户；点账户查看全部流水（普通账户跳过不计收支，本身设为不计收支的账户全部计入）；账户可设备注、可设为「不计收支」。
- **备忘录**：底部导航独立入口；备忘支持标题、正文、两级分类（大类 → 小类）；设置中可关闭备忘录入口，内容保留不删除；备忘录分类可增删改。
- **设置**：支出/入账/备忘录分类管理（保存才生效，未保存离开会提示）、资金账户管理、导出 JSON（显示导出路径，可复制）、导入 JSON（默认列出导出目录，可选其他位置）、检查更新、清空记录、恢复默认。
- **应用内更新**：默认从本仓库 Release 读取最新版本（优先读 Release 附带的 `latest.json` 清单，读不到再走 GitHub API）→ 显示更新说明 → 下载 → 调起系统安装器。

## 应用内更新说明

- 默认更新源：GitHub 仓库 `zyyjxy/yz-ledger`（已写在 `lib/updater.dart` 的 `kUpdateRepo` 里，设置里「更新源」留空即用它）。
- 读取顺序：
  1. `https://github.com/zyyjxy/yz-ledger/releases/latest/download/latest.json` —— Release 附带的静态清单，不限流，国内也更容易访问；
  2. 清单读不到时回落到 `https://api.github.com/repos/zyyjxy/yz-ledger/releases/latest`（GitHub API，匿名每小时 60 次）。
- `latest.json` 结构：`version`、`version_code`、`apk_name`、`apk_url`、`size`、`sha256`、`notes`（见仓库里最新 Release 的附件）。
- 也可以在 **设置 → 检查更新 → 设置更新源** 里手动填写 `owner/repo` 或自建地址（自建地址需提供 `GET <地址>/releases/latest`，返回与 GitHub Release 同结构的 JSON，APK 地址用 `assets[].browser_download_url` 或 `apk_url`）。手填的更新源优先于默认值。
- 构建时可用 `--dart-define=UPDATE_REPO=owner/repo` 或 `--dart-define=UPDATE_HOST=https://...` 覆盖默认值。

### 发布新版本

1. 把 `pubspec.yaml` 的 `version: 2.5.0+8` 改成新的版本号与构建号（构建号必须比旧版大）。
2. 同步修改 `lib/updater.dart` 顶部的 `kAppVersion` / `kAppVersionCode`。
3. 打包：`$env:LEDGER_ABI='arm64-v8a'; .\build.ps1 -Release`
4. 在 GitHub 仓库创建 Release，Tag 写成 `vX.Y.Z`（与版本号一致），上传两个附件：
   - `YZLedger-X.Y.Z-arm64.apk`（`build\app\outputs\flutter-apk\app-release.apk`）；
   - `latest.json`：`version` / `version_code` / `apk_name` / `apk_url`（`https://github.com/zyyjxy/yz-ledger/releases/download/vX.Y.Z/YZLedger-X.Y.Z-arm64.apk`）/ `size` / `sha256` / `notes`。
5. 已装旧版的用户在「检查更新」里就能看到新版本并升级。

> 注意：release 包目前用本机 debug 签名（`signingConfigs.getByName("debug")`），方便自用与自测。换电脑构建或以后改用正式签名时，签名不同会导致无法覆盖安装，需要卸载重装（会丢失本机数据，请先导出备份）。

## 目录结构

```
lib/
  main.dart                 入口
  theme.dart                颜色/字号/圆角
  models.dart               Cat / Acc / Rec / Memo 等数据模型
  store.dart                数据层（ChangeNotifier + JSON 持久化）
  updater.dart              应用内更新（拉取 Release、下载、调起安装）
  utils.dart                金额、日期格式化
  icons.dart                分类/账户图标名 → assets/icost/*.webp
  pages/
    shell.dart              底部导航外壳（明细/统计/资产/备忘录/设置）+ FAB
    detail_page.dart        明细
    stats_page.dart         统计
    assets_page.dart        资产
    memo_page.dart          备忘录
    settings_page.dart      设置
  sheets/
    entry_sheet.dart        记一笔
    rec_detail_sheet.dart   账单详情
    month_sheet.dart        选月份
    filter_sheet.dart       明细筛选
    cat_edit_sheet.dart     账目分类/子分类编辑
    cat_edit_session.dart   分类编辑草稿会话（保存才生效）
    acc_edit_sheet.dart     账户编辑
    acc_records_sheet.dart  账户流水
    memo_sheet.dart         新建/编辑备忘
    memo_cat_sheet.dart     备忘录分类编辑
    update_sheet.dart       检查更新
  widgets/
    common.dart             Panel / Seg / GreenHeader / Sheet / Toast 等通用组件
    charts.dart             环形图、占比条、柱状图
    image_view.dart         账单图片缩略图与全屏预览
assets/icost/               分类与账户图标
```

## 构建

工具链不在 PATH 里，`build.ps1` 已把环境变量写全（Flutter / Android SDK / JDK / 国内镜像 / Gradle 缓存目录）。

```powershell
# MuMu 模拟器（x86_64）调试包，并安装到模拟器
.\build.ps1 -Emulator -Install

# 真机（arm64-v8a）release 包
.\build.ps1 -Release
```

产物：`build\app\outputs\flutter-apk\app-debug.apk` / `app-release.apk`。

单独调试（热重载）：

```powershell
$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
$env:PUB_HOSTED_URL='https://pub.dev'
$env:PUB_CACHE='E:\dev\pub-cache'
$env:GRADLE_USER_HOME='E:\agent\workforce\_tools\gradle-home'
$env:ANDROID_HOME='E:\dev\android-sdk'
$env:JAVA_HOME='C:\Program Files\Eclipse Adoptium\jdk-21.0.12.101-hotspot'
$env:TMP='E:\dev\tmp'; $env:TEMP='E:\dev\tmp'
E:\dev\flutter\bin\flutter.bat run
```

## 依赖镜像说明

- Gradle 发行版用 `-bin.zip`（本机 `_tools\gradle-home\wrapper\dists` 已有缓存，不会重新下载 200MB 的 `-all` 包）。
- Maven 依赖走阿里云镜像 + Flutter 引擎镜像（`_tools\gradle-home\init.d\mirrors.gradle` 注入；本机缓存目录不在仓库里，换机器可自行配置镜像）。
- pub 与 Flutter 引擎产物走 `pub.flutter-io.cn` / `storage.flutter-io.cn`。
- 工程里没有 `ndkVersion`，避免构建时触发 NDK 下载；ABI 由环境变量 `LEDGER_ABI` 控制（`arm64-v8a` / `x86_64`，留空打全量）。
