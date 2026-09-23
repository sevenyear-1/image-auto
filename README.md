# 批量裁剪与重命名

一款 Android 批量文件处理工具：可视化框选裁剪区域 + 自定义模板批量重命名，处理结果另存为新文件，原图不被修改。

## 功能

- **双入口选文件**：从相册选择 / 从文件夹浏览选择（`file_picker`）
- **批量裁剪**（仅图片）：可视化框选裁剪区域，逐张预览裁剪效果
- **批量重命名**（图片 + 视频）：图片、GIF 动图、视频（mp4/mov/avi/mkv/webm/3gp/m4v/flv/wmv）均可批量改名
- **两种流程**：裁剪+重命名 / 仅重命名
- **自定义命名模板**：支持 `{prefix}` 前缀、`{seq}` 序号、`{seq:4}` 位数、`{date}` 日期、`{original}` 原名
- **记忆上次设置**：裁剪框位置、命名模板自动保存，下次打开自动恢复
- **输出设置**：图片格式（跟随原图/JPG/PNG/WebP）、JPG 质量、最大边长限制、自定义输出文件夹、重名冲突处理（追加序号/跳过/覆盖）
- **保存位置**：默认文件夹 / 每次询问（处理前弹目录选择器）
- **处理结果**：保存到手机相册指定文件夹，可一键打开相册查看
- **首页双击返回退出**，防止误触退出

## 使用流程

```
选择模式 → 选择图片 → 框选裁剪区域（第一张定框，全组套用）→ 设置命名规则 → 批量处理
```

## 版本

| 版本 | 说明 |
|------|------|
| v1.1.2 | 稳定版（自研裁剪交互，含等比比例） |
| v1.2.6 | 最终版（开源裁剪库、自由裁剪、无 EXIF、坐标修复、打开相册修复） |
| v1.3.0 | 从文件夹打开、批量重命名支持视频、保存位置设置 |

## 构建方法

```bash
# 环境变量
set JAVA_HOME=C:\Users\1\.workbuddy\jdk17\jdk-17.0.2
set ANDROID_HOME=C:\Users\1\.workbuddy\android-sdk
set PUB_HOSTED_URL=https://pub.flutter-io.cn
set FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn

# 构建（默认全架构，约 53MB）
cd /d "C:\Users\1\WorkBuddy\image auto\crop_app"
C:\Users\1\.workbuddy\flutter-sdk\flutter\bin\flutter.bat build apk --release

# 瘦身版（仅 arm64 主流手机，约 19MB）
C:\Users\1\.workbuddy\flutter-sdk\flutter\bin\flutter.bat build apk --release --target-platform android-arm64
```

输出：`build/app/outputs/flutter-apk/app-release.apk`

## 技术栈

- Flutter 3.47 + Dart
- 图片裁剪：`crop_your_image` 2.0（纯 Flutter）
- 图片处理：`image` 包（解码/裁剪/编码）
- 文件选择：`image_picker`（相册）+ `file_picker`（文件夹/视频）
- 文件保存：Android MediaStore（图片走 Images、视频走 Video，Android 10+）/ 公共目录（Android 9-）
- 持久化：`shared_preferences`

## 项目结构

```
lib/
├── main.dart              # 入口
├── models/                # 数据模型
│   ├── crop_rect.dart     #   裁剪框（相对坐标 0~1）
│   └── selected_image.dart #  选中图片
├── services/              # 服务层
│   ├── app_settings.dart  #   设置持久化
│   ├── image_processor.dart # 图片解码/裁剪/编码
│   ├── rename_service.dart #  命名模板解析
│   └── save_service.dart  #   保存通道
├── widgets/
│   └── crop_editor.dart   # 裁剪编辑器（封装 crop_your_image）
└── pages/
    ├── select_page.dart   # 选图 + 模式
    ├── crop_page.dart     # 裁剪页
    ├── rename_page.dart   # 命名页
    ├── process_page.dart  # 处理页
    ├── settings_page.dart # 设置页
    └── about_page.dart    # 关于页
```
