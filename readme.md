# 开启iis服务器目录浏览美化

## IIS 配置建议

1. 确保网页根目录文件夹存在且有读取权限
2. 在 `web.config` 中配置允许的文件类型
3. 如需限制访问，可添加身份验证

```xml
<configuration>
    <system.webServer>
        <directoryBrowse enabled="false" />
    </system.webServer>
</configuration>
```

4. 网站目录结构如下：

```
网站根目录/
├── Default.aspx          ← 文件列表页面
├── Download.ashx         ← 批量打包下载处理程序
├── Thumbnail.ashx        ← 低分辨率缩略图处理程序
├── Default_exclude.json  ← 存放需排除的文件/文件夹
├── Default_exclude.xml（可选）
├── App_Data/             ← 缩略图缓存目录（不存在时会自动创建）
├── {others}
└── web.config
```

> **部署清单**：`Default.aspx`、`Download.ashx`、`Thumbnail.ashx`、`web.config` 必须放在**同一个目录**（即 `Default.aspx` 所在目录）。只复制 `Default.aspx` 会导致批量下载和缩略图请求返回 404，页面出现破图。

####  配置 IIS 默认文档

1. 打开 **IIS 管理器**
2. 选择需要配置的网站
3. 双击 **默认文档**
4. 确保 `Default.aspx` 在列表中，如没有则添加

#### web.config 文件

在网站根目录打开 `web.config` ，确认如下关键内容是否一致：

```xml
<?xml version="1.0" encoding="UTF-8"?>
<configuration>
    <!-- <system.web>
        <compilation debug="true" targetFramework="4.7.2" />
        <httpRuntime targetFramework="4.7.2" />
    </system.web> -->
    <system.webServer>
        <defaultDocument>
        <files>
            <clear />
            <add value="Default.aspx" />
        </files>
        </defaultDocument>
        <directoryBrowse enabled="false" />
    </system.webServer>
</configuration>
```

#### 检查应用程序池设置

1. 打开 **IIS 管理器** → **应用程序池**
2. 找到对应网站的应用程序池
3. 右键 → **高级设置**
4. 确保：
   - `.NET CLR 版本` = `v4.0`
   - `托管管道模式` = `Integrated`

#### 设置文件夹权限

```powershell
# 给 IIS 用户授予读取权限
icacls "{your_folder_path}" /grant "IIS_IUSRS:(OI)(CI)R"
```

## 启用 ASP.NET 功能

1. 打开 **控制面板** → **程序和功能**
2. **启用或关闭 Windows 功能**
3. 展开 **Internet Information Services**
4. 确保勾选：
   - `ASP.NET 4.8`
   - `.NET Extensibility 4.8`
   - `ISAPI Extensions`
   - `ISAPI Filters`

### 🛠️ 快速验证

创建 [`test.aspx`](test.aspx) 测试文件验证 ASP.NET 是否工作：


访问 `http://{your_website_url}/test.aspx`，如果正常显示则 ASP.NET 配置正确。

### 📋 检查清单

-  `Downloads` 文件夹已创建
-  `Default.aspx` 在默认文档列表中
-  `web.config` 文件存在且配置正确
-  应用程序池使用 .NET 4.x
-  IIS_IUSRS 有文件夹读取权限
-  ASP.NET 功能已启用

完成以上检查后，重启 IIS

## 配置排除内容

### 方案一

在网站根目录内创建 [`Default_exclude.json`](Default_exclude.json) ，根据需求新增需要排除的文件或文件夹

```json
{
  // 需要排除的文件
  "excludedFiles": [
    "{file_name}"
  ],
  // 需要排除的文件夹
  "excludedFolders": [
    "{folder_name}"
  ]
}
```

### 方案二

1. 创建 `Default_exclude.xml`

2. 把 [Default.aspx](Default.aspx) 中的 `private void LoadExcludeConfig()` 函数修改为 [`Default_exclude_xml.aspx`](Default_exclude_xml.aspx) 中的函数，以读取 XML 文件


### 📋 方案对比

| 方案     | 优点                    | 缺点                | 推荐度 |
| :------- | :---------------------- | :------------------ | :----- |
| **JSON** | 格式标准，易读          | .NET 4.0 需手动解析 | ⭐⭐⭐⭐   |
| **XML**  | .NET 原生支持，结构清晰 | 文件稍大            | ⭐⭐⭐⭐   |

## 配置 Default.aspx

在网站根目录内创建 `Default.aspx` ，将 [`Default.aspx`](Default.aspx) 中的内容拷贝至本地 `Default.aspx` 内，并另存为 `UTF-8 with BOM` 编码**（重要）**，覆盖原 `Default.aspx`

## 批量下载与缩略图预览

### 批量下载

- 每个文件、文件夹左侧都有复选框，勾选后行会高亮，工具条实时显示“已选择 N 项（文件夹 X / 文件 Y）”。
- 点击 **下载选中项 ( ZIP )** 会由 `Download.ashx` 将这些项目统一打包为一个 ZIP 并触发下载。
- 选中文件夹时**递归包含其下所有文件**，并继续遵循 `Default_exclude.json` 的排除规则；`App_Data` 与三个处理程序自身永远不会被打包。
- 打包过程中页面显示“正在打包…”，完成后提示“下载已开始”；失败时显示具体错误。
- 全选复选框只作用于当前搜索结果中可见的行，避免误选被过滤掉的项目。

### 缩略图预览（按需加载）

- 默认关闭。点击 **缩略图预览：开/关** 可切换图片与视频封面的预览列。
- 所有 `<img>` 初始只有 `data-src`，**没有 `src`**；开启后由 `IntersectionObserver` 仅在元素进入视口（提前 150px）时才赋值 `src` 发起请求，滚动离开的不再重复加载。
- 请求指向 `Thumbnail.ashx?path=...`，该处理程序只返回最大 240×180、JPEG 质量 65 的小图；**不会把原图或视频原文件字节发送给浏览器**。
- 生成的缩略图缓存在 `App_Data/ThumbCache/`，缓存键包含源文件修改时间与大小，源文件更新后会自动失效。首次请求时会自动创建该目录；**若 `App_Data` 不可写或创建失败，只在内存中生成并直接返回，缩略图依然可用**，目录缺失本身不会导致破图。
- 排查破图：打开浏览器开发者工具的 Network 面板，查看 `Thumbnail.ashx?path=...` 的状态码。404 表示处理程序未复制到同目录；500 表示处理程序编译/运行时出错。若请求失败，页面会显示 📷 占位符并在 Console 输出警告。
- 诊断模式：在浏览器中直接访问 `Thumbnail.ashx?debug=1&path=<文件相对路径>`，会返回纯文本诊断信息（处理程序根目录、解析后的物理路径、文件是否存在、缓存目录是否可写、System.Drawing 是否可用等）。若连诊断模式都返回 ASP.NET 错误页，请把错误页中的编译器错误消息发出来。
- 视频预览资源按以下优先级查找（均不会读取视频本身）：
  1. 同目录下的同名封面：`视频名.jpg` / `.jpeg` / `.png`，或 `视频名.mp4.jpg`
  2. 同目录下的 `视频名.thumb.jpg`、`视频名_thumb.jpg`、`视频名-cover.jpg` 等
  3. 同目录 `_thumbs/` 或 `thumbs/` 子目录中的同名封面
  4. 找不到封面时显示统一的占位图；如需自动抽帧，见下方 ffmpeg 配置。

### 可选：用 ffmpeg 为视频生成封面

在 `web.config` 的 `appSettings` 中调整：

```xml
<add key="ThumbnailUseFfmpeg" value="true" />
<add key="ThumbnailFfmpegPath" value="C:\ffmpeg\bin\ffmpeg.exe" />
<add key="ThumbnailSeekSeconds" value="1" />
```

开启后，若视频没有现成封面，`Thumbnail.ashx` 会用 ffmpeg 抽取一帧并缩略，结果仍写入缓存。抽帧失败时回退到占位图。

### 其他可调项

| 配置项 | 默认值 | 说明 |
| :-- | :-- | :-- |
| `ThumbnailMaxWidth` / `ThumbnailMaxHeight` | 240 / 180 | 预览图最大尺寸，等比缩放 |
| `ThumbnailQuality` | 65 | JPEG 压缩质量（1-100） |
| `ThumbnailMaxSourceBytes` | 52428800 | 单个源文件参与缩略图生成的大小上限，超过则用占位图 |

> 注意：`Download.ashx` 使用传统 ZIP（单条目上限 4 GB），超大文件请单独下载。