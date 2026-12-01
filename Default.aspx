<%@ Page Language="C#" AutoEventWireup="true" %>
<%@ Import Namespace="System.IO" %>
<%@ Import Namespace="System.Web" %>

<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Download - File List</title>
    <style>
        body { 
            font-family: Arial, sans-serif; 
            max-width: 1200px;
            min-width: 418px;
            margin: 0 auto; 
            padding: 20px; 
            background: #f5f5f5; 
        }
        .container { 
            background: white; 
            padding: 30px; 
            border-radius: 8px; 
            box-shadow: 0 2px 10px rgba(0,0,0,0.1); 
        }
        h1 { 
            color: #333; 
            border-bottom: 2px solid #0078d4; 
            padding-bottom: 10px; 
        }
        .path-info {
            background: #e8f4fc;
            padding: 10px 15px;
            border-radius: 4px;
            margin: 15px 0;
            font-family: monospace;
            color: #0078d4;
        }
        .file-table {
            width: 100%;
            border-collapse: collapse;
            border-spacing: 0 10px;  /**/
            margin-top: 20px;
        }
        .file-table th {
            background: #0078d4;
            color: white;
            padding: 12px;
            text-align: left;
            /* border: none;   */
        }
        .file-table td {
            padding: 10px 12px;
        }
        .file-item { 
            transition: all 0.2s; 
        }
        .file-item:hover { 
            background: #f0f0f0; 
            box-shadow: 0 4px 8px rgba(0,0,0,0.1);  
            transform: translateX(5px);
            /* transform: scale(1.005); */
        }
        /* .file-item td {
            border-radius: 6px;         给单元格添加圆角
            border: 1px solid #eee;     可选：添加边框
        } */
        .file-item td:first-child {  
            border-top-left-radius: 8px;
            border-bottom-left-radius: 8px;
        }

        .file-item td:last-child {  
            border-top-right-radius: 8px;
            border-bottom-right-radius: 8px;
        }
        .file-icon {
            margin-right: 8px;
        }
        .file-name {
            color: #0078d4;
            text-decoration: none;
            /* 添加以下换行样式 */
            word-break: break-all;      /* 强制在任意字符间断行 */
            word-wrap: break-word;      /* 允许单词内断行 */
            display: inline-block;      /* 使宽度限制生效 */
            max-width: 100%;            /* 限制最大宽度 */
        }
        .file-name:hover {
            text-decoration: underline;
        }
        .folder-name {
            color: #d4a017;
            font-weight: bold;
        }
        .size-info {
            color: #666;
        }
        .date-info {
            color: #888;
            font-size: 0.9em;
        }
        .search-box {
            margin: 15px 0;
        }
        .search-box input {
            padding: 8px 12px;
            border: 1px solid #ddd;
            border-radius: 4px;
            width: 268px;
        }
        .search-box button {
            padding: 8px 16px;
            background: #0078d4;
            color: white;
            border: none;
            border-radius: 4px;
            cursor: pointer;
        }
        .stats {
            margin-top: 15px;
            padding: 10px;
            background: #f9f9f9;
            border-radius: 4px;
            color: #666;
        }
        /* 批量选择与缩略图预览 */
        .select-col {
            width: 38px;
            text-align: center;
        }
        .select-col input {
            width: 16px;
            height: 16px;
            cursor: pointer;
            accent-color: #0078d4;
        }
        .preview-col {
            width: 132px;
            display: none;
        }
        body.thumbs-on .preview-col {
            display: table-cell;
        }
        .preview-cell {
            text-align: center;
            vertical-align: middle;
        }
        .thumb {
            width: 120px;
            height: 90px;
            object-fit: contain;
            background: #f4f6f8;
            border: 1px solid #e3e8ef;
            border-radius: 4px;
            display: block;
            margin: 0 auto;
        }
        .preview-placeholder {
            font-size: 24px;
            opacity: 0.75;
        }
        .file-item.selected {
            background: #e8f4fc;
            box-shadow: inset 3px 0 0 #0078d4;
        }
        .file-item.selected:hover {
            background: #dcefff;
        }
        .selection-bar {
            display: flex;
            flex-wrap: wrap;
            align-items: center;
            gap: 10px;
            margin: 15px 0;
            padding: 12px 15px;
            background: #f3f8fd;
            border: 1px solid #d6e8f7;
            border-radius: 6px;
        }
        .selection-summary {
            font-weight: bold;
            color: #1b4f72;
            margin-right: auto;
        }
        .selection-bar button {
            padding: 8px 14px;
            border: 1px solid #c9d9e8;
            border-radius: 4px;
            background: white;
            color: #234;
            cursor: pointer;
            font-size: 14px;
        }
        .selection-bar button:hover:not(:disabled) {
            border-color: #0078d4;
            color: #0078d4;
        }
        .selection-bar button:disabled {
            opacity: 0.5;
            cursor: not-allowed;
        }
        .selection-bar .primary {
            background: #0078d4;
            color: white;
            border-color: #0078d4;
            font-weight: bold;
        }
        .selection-bar .primary:hover:not(:disabled) {
            background: #0067b8;
            color: white;
        }
        .selection-bar .primary:disabled {
            background: #9ec9e8;
            color: white;
        }
        .toast {
            position: fixed;
            right: 24px;
            bottom: 24px;
            max-width: 420px;
            padding: 12px 18px;
            border-radius: 6px;
            color: white;
            background: #333;
            box-shadow: 0 6px 20px rgba(0,0,0,0.25);
            z-index: 9999;
            opacity: 0;
            transform: translateY(10px);
            pointer-events: none;
            transition: all 0.2s;
        }
        .toast.show {
            opacity: 1;
            transform: translateY(0);
        }
        .toast.success { background: #107c10; }
        .toast.error { background: #c4314b; }
        .toast.info { background: #0078d4; }
    </style>
</head>
<body>
    <div class="container">
        <h1>📁 文件列表</h1>
        
        <div class="path-info">
            📍 当前路径：<%= GetCurrentPath() %>
        </div>

        <div class="search-box">
            <input type="text" id="searchInput" placeholder="搜索文件名..." />
            <button onclick="searchFiles()">搜索</button>
        </div>

        <div class="selection-bar">
            <span class="selection-summary" id="selectionSummary">已选择 0 项</span>
            <button type="button" class="primary" id="downloadSelectedBtn" disabled>⬇ 下载选中项 ( ZIP )</button>
            <button type="button" id="clearSelectionBtn" disabled>清空选择</button>
            <button type="button" id="toggleThumbsBtn" aria-pressed="false">🖼 缩略图预览：关</button>
        </div>

        <table class="file-table" id="fileTable">
            <thead>
                <tr>
                    <th class="select-col"><input type="checkbox" id="selectAll" title="全选 / 取消全选（仅当前可见项）" /></th>
                    <th class="preview-col">预览</th>
                    <th style="width: 43%;">名称</th>
                    <th style="width: 17%;">大小</th>
                    <th style="width: 26%;">修改日期</th>
                </tr>
            </thead>
            <tbody>
                <% 
                    string[] files = GetFiles();
                    string[] folders = GetFolders();
                    
                    // 显示上级目录
                    if (!IsRootPath()) { 
                        string currentPath = GetCurrentPath().TrimStart('/');  // 去掉前导斜杠
                        int lastSlash = currentPath.LastIndexOf('/');
                        string parentPath = lastSlash > 0 ? currentPath.Substring(0, lastSlash) : "";
                        
                        // 如果 parentPath 为空，说明上一级是根目录，链接不应带 path 参数
                        string parentLink = GetVirtualDirPrefix();
                        if (!string.IsNullOrEmpty(parentPath))
                        {
                            parentLink += "?path=" + Server.UrlEncode(parentPath);
                        }
                %>
                <tr class="file-item">
                    <td class="select-col"></td>
                    <td class="preview-col"></td>
                    <td>
                        <span class="file-icon">📁</span>
                        <!-- 使用计算后的 parentLink -->
                        <a href="<%= parentLink %>" class="folder-name">..</a>
                    </td>
                    <td class="size-info">-</td>
                    <td class="date-info">-</td>
                </tr>
                <% } %>
                
                <% 
                    // 显示文件夹
                    string folderPath = GetCurrentPath().TrimStart('/');
                    foreach (string folder in folders)
                    {
                        string nextPath = string.IsNullOrEmpty(folderPath) 
                            ? folder 
                            : folderPath + "/" + folder;
                            
                        // 构建文件夹链接
                        string folderLink = GetVirtualDirPrefix();
                        // 只有当 nextPath 不为空时才添加 ?path=...
                        // 注意：这里 nextPath 理论上不会为空，因为 folder 不为空
                        // 但为了保险起见，如果是在根目录点击第一个文件夹，nextPath 就是文件夹名
                        folderLink += "?path=" + Server.UrlEncode(nextPath);
                %>
                <tr class="file-item">
                    <td class="select-col">
                        <input type="checkbox" class="row-check" data-kind="folder" data-path="<%= HttpUtility.HtmlAttributeEncode(nextPath) %>" title="选择整个文件夹（递归下载）" />
                    </td>
                    <td class="preview-col preview-cell"><span class="preview-placeholder">📁</span></td>
                    <td>
                        <span class="file-icon">📁</span>
                        <a href="<%= folderLink %>" class="folder-name"><%= folder %></a>
                    </td>
                    <td class="size-info">-</td>
                    <td class="date-info">-</td>
                </tr>
                <% } %>
                
                <% 
                    // 显示文件
                    foreach (string file in files)
                    {
                        string filePath = Path.Combine(GetCurrentPhysicalPath(), file);
                        FileInfo fileInfo = new FileInfo(filePath);
                        string fileSize = FormatFileSize(fileInfo.Length);
                        string fileDate = fileInfo.LastWriteTime.ToString("yyyy-MM-dd HH:mm");
                        string fileIcon = GetFileIcon(file);
                        
                        // 相对站点根目录的路径：用于文件链接、缩略图与批量下载
                        string pathParam = Request.QueryString["path"];
                        string cleanPath = (pathParam ?? "").Replace('\\', '/').Trim('/');
                        string relativePath = string.IsNullOrEmpty(cleanPath) ? file : cleanPath + "/" + file;

                        // 构建文件下载链接
                        string virtualDir = GetVirtualDirPrefix();
                        if (virtualDir.EndsWith("/"))
                        {
                            virtualDir = virtualDir.TrimEnd('/');
                        }
                        string fileUrl = virtualDir + "/" + relativePath;

                        bool previewable = IsPreviewableFile(file);
                        string thumbUrl = "Thumbnail.ashx?path=" + Server.UrlEncode(relativePath);
                %>
                <tr class="file-item">
                    <td class="select-col">
                        <input type="checkbox" class="row-check" data-kind="file" data-path="<%= HttpUtility.HtmlAttributeEncode(relativePath) %>" title="选择此文件" />
                    </td>
                    <td class="preview-col preview-cell">
                        <% if (previewable) { %>
                        <img class="thumb" data-src="<%= HttpUtility.HtmlAttributeEncode(thumbUrl) %>" alt="<%= HttpUtility.HtmlAttributeEncode(file) %> 的缩略图" loading="lazy" decoding="async" width="120" height="90" />
                        <% } else { %>
                        <span class="preview-placeholder"><%= fileIcon %></span>
                        <% } %>
                    </td>
                    <td>
                        <span class="file-icon"><%= fileIcon %></span>
                        <a href="<%= fileUrl %>" class="file-name" download><%= file %></a>
                    </td>
                    <td class="size-info"><%= fileSize %></td>
                    <td class="date-info"><%= fileDate %></td>
                </tr>
                <% } %>
            </tbody>
        </table>
        
        <div class="stats">
            共 <%= folders.Length %> 个文件夹，<%= files.Length %> 个文件
        </div>
    </div>
    
    <script>
        function searchFiles() {
            const input = document.getElementById('searchInput');
            const filter = input.value.toUpperCase();
            const table = document.getElementById('fileTable');
            const rows = table.tBodies[0].rows;

            // 第 0 列现在是复选框，名称在第 2 列
            for (let i = 0; i < rows.length; i++) {
                const nameCell = rows[i].cells[2];
                if (nameCell) {
                    const text = (nameCell.textContent || nameCell.innerText || '').toUpperCase();
                    rows[i].style.display = text.indexOf(filter) > -1 ? '' : 'none';
                }
            }
            if (window.updateSelectionState) {
                window.updateSelectionState();
            }
        }

        (function () {
            const table = document.getElementById('fileTable');
            const checks = Array.prototype.slice.call(table.querySelectorAll('.row-check'));
            const selectAll = document.getElementById('selectAll');
            const summary = document.getElementById('selectionSummary');
            const downloadBtn = document.getElementById('downloadSelectedBtn');
            const clearBtn = document.getElementById('clearSelectionBtn');
            const toggleBtn = document.getElementById('toggleThumbsBtn');
            let toastTimer = null;

            function rowOf(check) {
                return check.parentNode.parentNode;
            }

            function visibleChecks() {
                return checks.filter(function (check) {
                    return rowOf(check).style.display !== 'none';
                });
            }

            function showToast(message, type) {
                const toast = document.getElementById('toast');
                if (!toast) return;
                toast.textContent = message;
                toast.className = 'toast show ' + (type || 'info');
                clearTimeout(toastTimer);
                toastTimer = setTimeout(function () {
                    toast.className = 'toast';
                }, 4500);
            }

            function updateSelection() {
                const selected = checks.filter(function (check) { return check.checked; });
                const visible = visibleChecks();
                let folders = 0;
                let files = 0;
                selected.forEach(function (check) {
                    if (check.getAttribute('data-kind') === 'folder') folders++;
                    else files++;
                });

                checks.forEach(function (check) {
                    const row = rowOf(check);
                    if (check.checked) row.classList.add('selected');
                    else row.classList.remove('selected');
                });

                let text = '已选择 ' + selected.length + ' 项（文件夹 ' + folders + ' / 文件 ' + files + '）';
                if (selected.length !== visible.filter(function (c) { return c.checked; }).length) {
                    text += '，当前可见 ' + visible.filter(function (c) { return c.checked; }).length + ' 项';
                }
                summary.textContent = text;
                downloadBtn.disabled = selected.length === 0;
                clearBtn.disabled = selected.length === 0;

                const checkedVisible = visible.filter(function (c) { return c.checked; }).length;
                selectAll.checked = visible.length > 0 && checkedVisible === visible.length;
                selectAll.indeterminate = checkedVisible > 0 && checkedVisible < visible.length;
            }

            window.updateSelectionState = updateSelection;

            checks.forEach(function (check) {
                check.addEventListener('change', updateSelection);
            });

            selectAll.addEventListener('change', function () {
                visibleChecks().forEach(function (check) {
                    check.checked = selectAll.checked;
                });
                updateSelection();
            });

            clearBtn.addEventListener('click', function () {
                checks.forEach(function (check) { check.checked = false; });
                updateSelection();
                showToast('已清空选择', 'info');
            });

            function stamp() {
                const d = new Date();
                function p(n) { return n < 10 ? '0' + n : '' + n; }
                return d.getFullYear() + p(d.getMonth() + 1) + p(d.getDate()) + '_' +
                       p(d.getHours()) + p(d.getMinutes()) + p(d.getSeconds());
            }

            downloadBtn.addEventListener('click', function () {
                const paths = checks.filter(function (c) { return c.checked; })
                                    .map(function (c) { return c.getAttribute('data-path'); });
                if (paths.length === 0) return;

                const url = 'Download.ashx?items=' + encodeURIComponent(paths.join('|'));
                if (typeof fetch !== 'function') {
                    window.location.href = url;
                    showToast('已触发下载：' + paths.length + ' 项', 'success');
                    return;
                }

                downloadBtn.disabled = true;
                showToast('正在打包 ' + paths.length + ' 项，请稍候…', 'info');
                fetch(url, { credentials: 'same-origin' })
                    .then(function (response) {
                        if (!response.ok) {
                            return response.text().then(function (message) {
                                throw new Error(message || ('HTTP ' + response.status));
                            });
                        }
                        return response.blob();
                    })
                    .then(function (blob) {
                        const objectUrl = URL.createObjectURL(blob);
                        const link = document.createElement('a');
                        link.href = objectUrl;
                        link.download = 'batch_download_' + stamp() + '.zip';
                        document.body.appendChild(link);
                        link.click();
                        document.body.removeChild(link);
                        setTimeout(function () { URL.revokeObjectURL(objectUrl); }, 60000);
                        showToast('下载已开始：' + paths.length + ' 项已打包为 ZIP', 'success');
                    })
                    .catch(function (error) {
                        showToast('下载失败：' + error.message, 'error');
                    })
                    .then(updateSelection);
            });

            // 缩略图：默认不设置 src，只有进入视口后才请求低分辨率预览资源
            function loadThumb(img) {
                if (img.getAttribute('data-loaded') === '1') return;
                const src = img.getAttribute('data-src');
                if (!src) return;
                img.setAttribute('data-loaded', '1');
                img.src = src;
            }

            function handleThumbError(img) {
                const src = img.getAttribute('data-src') || img.src;
                console.warn('缩略图加载失败：' + src + '（请确认 Thumbnail.ashx 与 Default.aspx 位于同一目录）');
                img.style.display = 'none';
                if (img.parentNode && !img.parentNode.querySelector('.thumb-fallback')) {
                    const fallback = document.createElement('span');
                    fallback.className = 'preview-placeholder thumb-fallback';
                    fallback.textContent = '📷';
                    fallback.title = '缩略图不可用，请检查 Thumbnail.ashx 是否已部署';
                    img.parentNode.appendChild(fallback);
                }
            }

            const thumbs = Array.prototype.slice.call(table.querySelectorAll('img.thumb'));
            thumbs.forEach(function (img) {
                img.addEventListener('error', function () { handleThumbError(img); });
            });
            if ('IntersectionObserver' in window) {
                const observer = new IntersectionObserver(function (entries) {
                    entries.forEach(function (entry) {
                        if (entry.isIntersecting) {
                            loadThumb(entry.target);
                            observer.unobserve(entry.target);
                        }
                    });
                }, { root: null, rootMargin: '150px 0px', threshold: 0.01 });
                thumbs.forEach(function (img) {
                    img.addEventListener('error', function () { observer.unobserve(img); });
                    observer.observe(img);
                });
            } else {
                thumbs.forEach(loadThumb);
            }

            toggleBtn.addEventListener('click', function () {
                const on = document.body.classList.toggle('thumbs-on');
                toggleBtn.setAttribute('aria-pressed', on ? 'true' : 'false');
                toggleBtn.textContent = on ? '🖼 缩略图预览：开' : '🖼 缩略图预览：关';
                if (on) {
                    showToast('缩略图预览已开启：仅加载可视区域内的低分辨率预览', 'info');
                }
            });

            updateSelection();
        })();
    </script>
    <div id="toast" class="toast" role="status" aria-live="polite"></div>
</body>
</html>

<script runat="server">
    // 排除的文件列表
    private string[] excludedFiles = null;
    // 排除的文件夹列表
    private string[] excludedFolders = null;
    
    // 加载排除配置
    private void LoadExcludeConfig()
    {
        if (excludedFiles != null && excludedFolders != null)
        {
            return;
        }
        
        try
        {
            string configPath = Server.MapPath("~/Default_exclude.json");
            if (File.Exists(configPath))
            {
                string json = File.ReadAllText(configPath);
                // 简单解析 JSON（兼容 .NET 4.0）
                excludedFiles = ExtractJsonArray(json, "excludedFiles");
                excludedFolders = ExtractJsonArray(json, "excludedFolders");
            }
        }
        catch
        {
            // 配置加载失败，使用默认值
        }
        
        // 始终排除程序自身的处理程序与缓存目录，配置加载失败时再补充默认值
        List<string> allFiles = new List<string>(excludedFiles ?? new string[0]);
        string[] builtInFiles = new string[]
        {
            "web.config", "Default.aspx", "Download.ashx", "Thumbnail.ashx",
            "Default_exclude.json", "Default_exclude.xml", "Default_exclude_xml.aspx"
        };
        foreach (string value in builtInFiles)
        {
            if (!ContainsIgnoreCase(allFiles, value)) allFiles.Add(value);
        }
        excludedFiles = allFiles.ToArray();

        List<string> allFolders = new List<string>(excludedFolders ?? new string[0]);
        string[] builtInFolders = new string[] { "other", "temp", "App_Data" };
        foreach (string value in builtInFolders)
        {
            if (!ContainsIgnoreCase(allFolders, value)) allFolders.Add(value);
        }
        excludedFolders = allFolders.ToArray();
    }

    private static bool ContainsIgnoreCase(List<string> values, string target)
    {
        foreach (string value in values)
        {
            if (string.Equals(value, target, StringComparison.OrdinalIgnoreCase)) return true;
        }
        return false;
    }

    // 判断文件是否参与缩略图预览（仅图片与视频）
    private static bool IsPreviewableFile(string fileName)
    {
        string extension = Path.GetExtension(fileName).ToLower();
        switch (extension)
        {
            case ".jpg":
            case ".jpeg":
            case ".png":
            case ".gif":
            case ".bmp":
            case ".mp4":
            case ".m4v":
            case ".mov":
            case ".avi":
            case ".mkv":
            case ".webm":
            case ".wmv":
            case ".flv":
                return true;
            default:
                return false;
        }
    }
    
    // 简单 JSON 数组提取（兼容 .NET 4.0）
    private string[] ExtractJsonArray(string json, string key)
    {
        List<string> result = new List<string>();
        string searchKey = "\"" + key + "\"";
        int keyIndex = json.IndexOf(searchKey);
        if (keyIndex < 0) return result.ToArray();
        
        int arrayStart = json.IndexOf('[', keyIndex);
        int arrayEnd = json.IndexOf(']', arrayStart);
        if (arrayStart < 0 || arrayEnd < 0) return result.ToArray();
        
        string arrayContent = json.Substring(arrayStart + 1, arrayEnd - arrayStart - 1);
        string[] items = arrayContent.Split(',');
        foreach (string item in items)
        {
            string clean = item.Trim().Trim('"').Trim();
            if (!string.IsNullOrEmpty(clean))
            {
                result.Add(clean);
            }
        }
        return result.ToArray();
    }

    // 添加新方法获取当前虚拟目录前缀
    private string GetVirtualDirPrefix()
    {
        // 获取当前请求路径，去掉文件名
        string path = Request.Path;
        int lastSlash = path.LastIndexOf('/');
        if (lastSlash > 0)
        {
            return path.Substring(0, lastSlash);
        }
        return "/";
    }

    // 获取当前物理路径
    private string GetCurrentPhysicalPath()
    {
        // 获取当前请求的虚拟路径（包含虚拟目录）
        string requestPath = Request.Path;
        
        // 获取 Default.aspx 所在的物理路径
        string basePath = Server.MapPath(Request.FilePath);
        basePath = Path.GetDirectoryName(basePath);
        
        // 确保路径末尾有分隔符
        if (!basePath.EndsWith(Path.DirectorySeparatorChar.ToString()))
        {
            basePath += Path.DirectorySeparatorChar;
        }
        
        string pathParam = Request.QueryString["path"];
        
        if (string.IsNullOrEmpty(pathParam) || pathParam == "..")
        {
            return basePath;
        }
        
        // 统一路径分隔符
        pathParam = pathParam.Replace('/', Path.DirectorySeparatorChar);
        string fullPath = Path.Combine(basePath, pathParam);
        
        // 安全验证 - 确保路径在应用程序目录内
        if (!fullPath.StartsWith(basePath))
        {
            return basePath;
        }
        
        return fullPath;
    }
    
    // 获取当前显示路径
    private string GetCurrentPath()
    {
        string pathParam = Request.QueryString["path"];
        if (string.IsNullOrEmpty(pathParam))
        {
            return "/";
        }
        // 确保只添加一个前导斜杠
        return "/" + pathParam.TrimStart('/');
    }
    
    // 判断是否为根路径
    private bool IsRootPath()
    {
        string pathParam = Request.QueryString["path"];
        return string.IsNullOrEmpty(pathParam) || pathParam.Trim('/') == "";
    }
    
    // 检查文件是否应该排除
    private bool IsFileExcluded(string fileName)
    {
        LoadExcludeConfig();
        string lowerName = fileName.ToLower();
        foreach (string excluded in excludedFiles)
        {
            if (lowerName == excluded.ToLower())
            {
                return true;
            }
        }
        return false;
    }
    
    // 检查文件夹是否应该排除
    private bool IsFolderExcluded(string folderName)
    {
        LoadExcludeConfig();
        string lowerName = folderName.ToLower();
        foreach (string excluded in excludedFolders)
        {
            if (lowerName == excluded.ToLower())
            {
                return true;
            }
        }
        return false;
    }
    
    // 获取文件列表
    private string[] GetFiles()
    {
        try
        {
            string[] files = Directory.GetFiles(GetCurrentPhysicalPath());
            List<string> filteredFiles = new List<string>();
            foreach (string file in files)
            {
                string fileName = Path.GetFileName(file);
                if (!IsFileExcluded(fileName))
                {
                    filteredFiles.Add(fileName);
                }
            }
            filteredFiles.Sort();
            return filteredFiles.ToArray();
        }
        catch
        {
            return new string[0];
        }
    }
    
    // 获取文件夹列表
    private string[] GetFolders()
    {
        try
        {
            string[] folders = Directory.GetDirectories(GetCurrentPhysicalPath());
            List<string> filteredFolders = new List<string>();
            foreach (string folder in folders)
            {
                string folderName = Path.GetFileName(folder);
                if (!IsFolderExcluded(folderName))
                {
                    filteredFolders.Add(folderName);
                }
            }
            filteredFolders.Sort();
            return filteredFolders.ToArray();
        }
        catch
        {
            return new string[0];
        }
    }
    
    // 格式化文件大小（已修复）
    private string FormatFileSize(long bytes)
    {
        string[] sizes = { "B", "KB", "MB", "GB", "TB" };
        int order = 0;
        double size = bytes;
        
        while (size >= 1024 && order < sizes.Length - 1)
        {
            order++;
            size /= 1024;
        }
        
        return string.Format("{0:0.##} {1}", size, sizes[order]);
    }
    
    // 获取文件图标（已修复）
    private string GetFileIcon(string fileName)
    {
        string extension = Path.GetExtension(fileName).ToLower();
        
        // 修改为传统 switch 语句
        switch (extension)
        {
            case ".pdf":
                return "📄";
            case ".doc":
            case ".docx":
                return "📝";
            case ".xls":
            case ".xlsx":
                return "📊";
            case ".ppt":
            case ".pptx":
                return "📽️";
            case ".zip":
            case ".rar":
            case ".7z":
                return "📦";
            case ".jpg":
            case ".jpeg":
            case ".png":
            case ".gif":
                return "🖼️";
            case ".mp3":
            case ".wav":
                return "🎵";
            case ".mp4":
            case ".avi":
                return "🎬";
            case ".exe":
                return "⚙️";
            case ".txt":
                return "📃";
            case ".html":
            case ".htm":
                return "🌐";
            case ".css":
                return "🎨";
            case ".js":
                return "📜";
            default:
                return "📄";
        }
    }
</script>