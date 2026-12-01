# 变更日志

本文件记录项目的所有重要变更，格式参考 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)。

## [Unreleased] - 2026-12-01

### Added

- **批量下载**：文件与文件夹均可勾选，统一打包为一个 ZIP 触发下载；选中文件夹时递归包含其内容，并遵循排除规则与路径安全校验。
  - 新增 `Download.ashx`：流式生成 ZIP（手写 ZIP 写入器，支持 UTF-8 文件名与 CRC32），单条目上限 4 GB。
  - 行选中高亮、实时统计（文件夹数 / 文件数）、全选（仅当前搜索可见项）、清空选择。
  - 下载中 / 完成 / 失败均有明确的 Toast 反馈。
- **缩略图预览模式**：新增“缩略图预览：开/关”按钮，同时适用于图片与视频封面。
  - 新增 `Thumbnail.ashx`：只输出最大 240×180、JPEG 质量 65 的低分辨率预览，绝不返回原图或视频原文件字节；结果缓存在 `App_Data/ThumbCache/`，缓存键包含源文件时间戳与大小。
  - 视频封面按顺序查找：同名封面 → `.thumb` / `_thumb` / `-cover` 侧车文件 → `_thumbs` / `thumbs` 子目录 → 可选 ffmpeg 抽帧 → 占位图。
  - 新增 `CHANGELOG.md`。

### Fixed

- 修复 .NET 4.0 下 `HttpServerUtility` 不存在 `HtmlAttributeEncode` 导致的编译错误（CS1061），改用 `HttpUtility.HtmlAttributeEncode`。
- `Thumbnail.ashx` 首次请求即尝试创建 `App_Data/ThumbCache/`，目录创建失败时仍以内存方式返回缩略图。
- 缩略图请求失败时改为显示 📷 占位符并在浏览器控制台输出诊断信息，避免直接显示破图。
- 修复 `/amoy` 这类 IIS 虚拟目录（未转换为应用程序）下 `Server.MapPath("~/")` 解析到站点根目录的问题：`Download.ashx` 与 `Thumbnail.ashx` 改为按处理程序自身路径解析物理根目录。
- `Thumbnail.ashx` 去掉对 `System.Configuration` 的编译依赖（改用 `System.Web.Configuration.WebConfigurationManager`），并新增 `?debug=1` 诊断模式。
- 修复 `Thumbnail.ashx` 的 CS0104 编译错误：`Encoder` 在 `System.Text` 与 `System.Drawing.Imaging` 之间存在歧义，改为 `System.Drawing.Imaging.Encoder.Quality`。

### Changed

- `Default.aspx`：预览列默认隐藏；图片 `<img>` 初始只有 `data-src`，仅在滚动进入视口（提前 150px）后才由 `IntersectionObserver` 赋值 `src` 发起请求。
- `Default.aspx`：搜索逻辑适配新增的复选框列，名称列由第 1 列调整为第 2 列。
- `Default_exclude.json`：排除 `Download.ashx`、`Thumbnail.ashx`、`Default_exclude_xml.aspx` 与 `App_Data`。
- `web.config`：新增缩略图相关 `appSettings`（尺寸、质量、源文件大小上限、ffmpeg 开关）及 `System.Configuration`、`System.Drawing` 程序集引用。
- `readme.md`：补充批量下载、缩略图预览、视频封面约定与 ffmpeg 配置说明。

## [1.0.4] - 2026-04-08

### Added

- 添加 MIT License（`LICENSE` 文件）。

### Fixed

- 修复文件管理器中路径链接生成错误：父级目录链接在根目录时不再携带 `path` 参数。
- 重构文件夹链接构建方式，修复文件下载路径在虚拟目录 + 子目录场景下的拼接错误。
- 统一路径分隔符处理，解决 URL 访问不一致的问题。
- 优化 `GetCurrentPath()`：根目录返回 `/` 而非空字符串。

## [1.0.3] - 2026-03-31

### Added

- `web.config` 添加 `defaultDocument` 配置，明确指定 `Default.aspx` 为默认页面。

### Removed

- 从 `Default.aspx` 中移除生产环境不需要的调试信息显示区域。

## [1.0.2] - 2026-03-31

### Added

- 添加长文件名换行样式（`word-break: break-all`、`word-wrap: break-word`、`max-width: 100%`），解决文件名过长导致的布局问题。

### Changed

- 使用 `GetVirtualDirPrefix()` 替代 `Request.ApplicationPath`，支持未转换为应用程序的虚拟目录部署场景。
- 重构 `GetCurrentPhysicalPath()` 的路径计算与目录穿越校验逻辑。

## [1.0.1] - 2026-03-31

### Added

- 添加临时调试信息显示，用于生产环境部署问题排查。

### Changed

- 优化文件浏览器样式：移除多余的边框与阴影，搜索框宽度由 300px 调整为 268px。
- 使用 `Request.ApplicationPath` 修复虚拟目录场景下的文件与文件夹链接。
- 改进 `GetCurrentPhysicalPath()`，使用 `Request.PhysicalApplicationPath` 提供更可靠的路径解析。

## [1.0.0] - 2026-03-31

### Added

- 初始版本：基于 IIS + ASP.NET WebForms 的目录浏览美化页面。
- 支持文件 / 文件夹列表、文件名搜索、上级目录导航与文件下载。
- 支持通过 `Default_exclude.json` / `Default_exclude.xml` 排除指定文件与文件夹。
- 提供 `test.aspx` 用于验证 ASP.NET 运行环境。
