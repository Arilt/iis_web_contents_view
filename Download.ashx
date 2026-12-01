<%@ WebHandler Language="C#" Class="DownloadHandler" %>

using System;
using System.Web;
using System.IO;
using System.Collections.Generic;
using System.Text;

public class DownloadHandler : IHttpHandler
{
    private static readonly string[] BuiltInExcludedFiles = new string[]
    {
        "web.config", "default.aspx", "download.ashx", "thumbnail.ashx",
        "default_exclude.json", "default_exclude.xml", "default_exclude_xml.aspx"
    };

    private static readonly string[] BuiltInExcludedFolders = new string[]
    {
        "app_data"
    };

    public bool IsReusable
    {
        get { return false; }
    }

    public void ProcessRequest(HttpContext context)
    {
        HttpResponse response = context.Response;
        bool started = false;

        try
        {
            string raw = context.Request.QueryString["items"];
            if (string.IsNullOrEmpty(raw))
            {
                Fail(context, "No item selected.");
                return;
            }

            string[] requested = raw.Split(new char[] { '|' }, StringSplitOptions.RemoveEmptyEntries);
            string root = GetHandlerRoot(context);
            ExclusionRules rules = new ExclusionRules(root);
            List<ZipEntry> entries = new List<ZipEntry>();

            foreach (string item in requested)
            {
                string relative = NormalizeRelativePath(item);
                if (relative == null)
                {
                    continue;
                }

                string physical = Path.GetFullPath(Path.Combine(root, relative.Replace('/', Path.DirectorySeparatorChar)));
                if (!physical.StartsWith(root, StringComparison.OrdinalIgnoreCase))
                {
                    continue;
                }

                if (Directory.Exists(physical))
                {
                    AddDirectory(physical, relative, rules, entries);
                }
                else if (File.Exists(physical))
                {
                    string name = relative.Substring(relative.LastIndexOf('/') + 1);
                    if (!rules.IsFileExcluded(name) && IsZipSafe(physical))
                    {
                        entries.Add(ZipEntry.ForFile(name, physical));
                    }
                }
            }

            if (entries.Count == 0)
            {
                Fail(context, "No downloadable file found in the selection.");
                return;
            }

            string fileName = "batch_download_" + DateTime.Now.ToString("yyyyMMdd_HHmmss") + ".zip";
            response.ContentType = "application/zip";
            response.AddHeader("Content-Disposition", "attachment; filename=\"" + fileName + "\"");
            response.Cache.SetCacheability(HttpCacheability.NoCache);
            response.BufferOutput = false;
            started = true;

            ZipWriter writer = new ZipWriter();
            writer.Write(response.OutputStream, entries);
            response.Flush();
        }
        catch (Exception ex)
        {
            if (!started)
            {
                Fail(context, "Package generation failed: " + ex.Message);
            }
        }
    }

    // Resolve the physical directory of this handler, which also works when the
    // site is deployed under an IIS virtual directory that is not an application.
    private static string GetHandlerRoot(HttpContext context)
    {
        string handlerPath = context.Server.MapPath(context.Request.FilePath);
        string directory = Path.GetDirectoryName(handlerPath);
        if (!directory.EndsWith(Path.DirectorySeparatorChar.ToString()))
        {
            directory += Path.DirectorySeparatorChar;
        }
        return directory;
    }

    private static void Fail(HttpContext context, string message)
    {
        HttpResponse response = context.Response;
        response.Clear();
        response.StatusCode = 400;
        response.ContentType = "text/plain; charset=utf-8";
        response.Write(message);
    }

    private static string NormalizeRelativePath(string input)
    {
        if (string.IsNullOrEmpty(input))
        {
            return null;
        }

        string value = input.Replace('\\', '/').Trim().TrimStart('/');
        if (value.Length == 0)
        {
            return null;
        }

        string[] parts = value.Split('/');
        List<string> clean = new List<string>();
        foreach (string part in parts)
        {
            if (part.Length == 0 || part == ".")
            {
                continue;
            }
            if (part == "..")
            {
                return null;
            }
            if (part.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0)
            {
                return null;
            }
            clean.Add(part);
        }

        if (clean.Count == 0 || string.Equals(clean[0], "app_data", StringComparison.OrdinalIgnoreCase))
        {
            return null;
        }

        return string.Join("/", clean.ToArray());
    }

    private static void AddDirectory(string physical, string relative, ExclusionRules rules, List<ZipEntry> entries)
    {
        string zipDir = relative.TrimEnd('/') + "/";
        entries.Add(ZipEntry.ForDirectory(zipDir));

        foreach (string file in Directory.GetFiles(physical))
        {
            string name = Path.GetFileName(file);
            if (rules.IsFileExcluded(name) || !IsZipSafe(file))
            {
                continue;
            }
            entries.Add(ZipEntry.ForFile(zipDir + name, file));
        }

        foreach (string dir in Directory.GetDirectories(physical))
        {
            string name = Path.GetFileName(dir);
            if (rules.IsFolderExcluded(name) || IsReparsePoint(dir))
            {
                continue;
            }
            AddDirectory(dir, zipDir + name, rules, entries);
        }
    }

    private static bool IsZipSafe(string path)
    {
        try
        {
            return new FileInfo(path).Length <= uint.MaxValue;
        }
        catch
        {
            return false;
        }
    }

    private static bool IsReparsePoint(string path)
    {
        try
        {
            return (File.GetAttributes(path) & FileAttributes.ReparsePoint) == FileAttributes.ReparsePoint;
        }
        catch
        {
            return true;
        }
    }

    private class ExclusionRules
    {
        private readonly string[] files;
        private readonly string[] folders;

        public ExclusionRules(string root)
        {
            List<string> configuredFiles = new List<string>();
            List<string> configuredFolders = new List<string>();

            try
            {
                string configPath = Path.Combine(root, "Default_exclude.json");
                if (File.Exists(configPath))
                {
                    string json = File.ReadAllText(configPath);
                    configuredFiles.AddRange(ExtractJsonArray(json, "excludedFiles"));
                    configuredFolders.AddRange(ExtractJsonArray(json, "excludedFolders"));
                }
            }
            catch
            {
                // Fall back to the built-in list.
            }

            files = Combine(configuredFiles, BuiltInExcludedFiles);
            folders = Combine(configuredFolders, BuiltInExcludedFolders);
        }

        private static string[] Combine(List<string> configured, string[] builtIn)
        {
            List<string> result = new List<string>();
            foreach (string value in configured)
            {
                result.Add(value.ToLowerInvariant());
            }
            foreach (string value in builtIn)
            {
                if (!result.Contains(value))
                {
                    result.Add(value);
                }
            }
            return result.ToArray();
        }

        private static string[] ExtractJsonArray(string json, string key)
        {
            List<string> result = new List<string>();
            string searchKey = "\"" + key + "\"";
            int keyIndex = json.IndexOf(searchKey, StringComparison.OrdinalIgnoreCase);
            if (keyIndex < 0)
            {
                return result.ToArray();
            }

            int start = json.IndexOf('[', keyIndex);
            int end = start < 0 ? -1 : json.IndexOf(']', start);
            if (start < 0 || end < 0)
            {
                return result.ToArray();
            }

            string content = json.Substring(start + 1, end - start - 1);
            foreach (string item in content.Split(','))
            {
                string clean = item.Trim().Trim('"').Trim();
                if (clean.Length > 0)
                {
                    result.Add(clean);
                }
            }
            return result.ToArray();
        }

        public bool IsFileExcluded(string name)
        {
            return Contains(files, name);
        }

        public bool IsFolderExcluded(string name)
        {
            return Contains(folders, name);
        }

        private static bool Contains(string[] values, string name)
        {
            string target = name.ToLowerInvariant();
            foreach (string value in values)
            {
                if (value == target)
                {
                    return true;
                }
            }
            return false;
        }
    }

    private class ZipEntry
    {
        public string Name;
        public string PhysicalPath;
        public bool IsDirectory;
        public DateTime Modified;

        public static ZipEntry ForFile(string name, string physicalPath)
        {
            return new ZipEntry
            {
                Name = name,
                PhysicalPath = physicalPath,
                IsDirectory = false,
                Modified = File.GetLastWriteTime(physicalPath)
            };
        }

        public static ZipEntry ForDirectory(string name)
        {
            return new ZipEntry
            {
                Name = name,
                PhysicalPath = null,
                IsDirectory = true,
                Modified = DateTime.Now
            };
        }
    }

    private class ZipWriter
    {
        private static readonly uint[] CrcTable = BuildCrcTable();

        private class CentralRecord
        {
            public string Name;
            public uint Crc;
            public uint Size;
            public ushort Time;
            public ushort Date;
            public uint Offset;
            public bool IsDirectory;
        }

        public void Write(Stream output, List<ZipEntry> entries)
        {
            List<CentralRecord> central = new List<CentralRecord>();
            long position = 0;

            foreach (ZipEntry entry in entries)
            {
                byte[] nameBytes = Encoding.UTF8.GetBytes(entry.Name);
                uint crc = 0;
                uint size = 0;

                if (!entry.IsDirectory)
                {
                    FileInfo info = new FileInfo(entry.PhysicalPath);
                    size = (uint)info.Length;
                    crc = ComputeCrc32(entry.PhysicalPath);
                }

                ushort time = ToDosTime(entry.Modified);
                ushort date = ToDosDate(entry.Modified);
                uint offset = (uint)position;

                WriteU32(output, 0x04034b50);
                WriteU16(output, 20);
                WriteU16(output, 0x0800);
                WriteU16(output, 0);
                WriteU16(output, time);
                WriteU16(output, date);
                WriteU32(output, crc);
                WriteU32(output, size);
                WriteU32(output, size);
                WriteU16(output, (ushort)nameBytes.Length);
                WriteU16(output, 0);
                output.Write(nameBytes, 0, nameBytes.Length);
                position += 30 + nameBytes.Length;

                if (!entry.IsDirectory)
                {
                    CopyFile(output, entry.PhysicalPath);
                    position += size;
                }

                central.Add(new CentralRecord
                {
                    Name = entry.Name,
                    Crc = crc,
                    Size = size,
                    Time = time,
                    Date = date,
                    Offset = offset,
                    IsDirectory = entry.IsDirectory
                });
            }

            long centralOffset = position;
            long centralSize = 0;

            foreach (CentralRecord record in central)
            {
                byte[] nameBytes = Encoding.UTF8.GetBytes(record.Name);
                WriteU32(output, 0x02014b50);
                WriteU16(output, 20);
                WriteU16(output, 20);
                WriteU16(output, 0x0800);
                WriteU16(output, 0);
                WriteU16(output, record.Time);
                WriteU16(output, record.Date);
                WriteU32(output, record.Crc);
                WriteU32(output, record.Size);
                WriteU32(output, record.Size);
                WriteU16(output, (ushort)nameBytes.Length);
                WriteU16(output, 0);
                WriteU16(output, 0);
                WriteU16(output, 0);
                WriteU16(output, 0);
                WriteU32(output, record.IsDirectory ? 0x10u : 0u);
                WriteU32(output, record.Offset);
                output.Write(nameBytes, 0, nameBytes.Length);
                centralSize += 46 + nameBytes.Length;
            }

            WriteU32(output, 0x06054b50);
            WriteU16(output, 0);
            WriteU16(output, 0);
            WriteU16(output, (ushort)central.Count);
            WriteU16(output, (ushort)central.Count);
            WriteU32(output, (uint)centralSize);
            WriteU32(output, (uint)centralOffset);
            WriteU16(output, 0);
        }

        private static void CopyFile(Stream output, string path)
        {
            using (FileStream input = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
            {
                byte[] buffer = new byte[64 * 1024];
                int read;
                while ((read = input.Read(buffer, 0, buffer.Length)) > 0)
                {
                    output.Write(buffer, 0, read);
                }
            }
        }

        private static uint ComputeCrc32(string path)
        {
            uint crc = 0xffffffffu;
            using (FileStream input = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
            {
                byte[] buffer = new byte[64 * 1024];
                int read;
                while ((read = input.Read(buffer, 0, buffer.Length)) > 0)
                {
                    for (int i = 0; i < read; i++)
                    {
                        crc = CrcTable[(crc ^ buffer[i]) & 0xff] ^ (crc >> 8);
                    }
                }
            }
            return crc ^ 0xffffffffu;
        }

        private static uint[] BuildCrcTable()
        {
            uint[] table = new uint[256];
            for (uint i = 0; i < 256; i++)
            {
                uint value = i;
                for (int bit = 0; bit < 8; bit++)
                {
                    value = (value & 1) != 0 ? (0xedb88320u ^ (value >> 1)) : (value >> 1);
                }
                table[i] = value;
            }
            return table;
        }

        private static ushort ToDosTime(DateTime value)
        {
            return (ushort)(((value.Hour & 0x1f) << 11) | ((value.Minute & 0x3f) << 5) | ((value.Second / 2) & 0x1f));
        }

        private static ushort ToDosDate(DateTime value)
        {
            int year = value.Year;
            if (year < 1980) year = 1980;
            if (year > 2107) year = 2107;
            return (ushort)((((year - 1980) & 0x7f) << 9) | ((value.Month & 0x0f) << 5) | (value.Day & 0x1f));
        }

        private static void WriteU16(Stream stream, ushort value)
        {
            stream.WriteByte((byte)value);
            stream.WriteByte((byte)(value >> 8));
        }

        private static void WriteU32(Stream stream, uint value)
        {
            stream.WriteByte((byte)value);
            stream.WriteByte((byte)(value >> 8));
            stream.WriteByte((byte)(value >> 16));
            stream.WriteByte((byte)(value >> 24));
        }
    }
}
