<%@ WebHandler Language="C#" Class="ThumbnailHandler" %>

using System;
using System.Web;
using System.Web.Configuration;
using System.IO;
using System.Text;
using System.Collections.Generic;
using System.Diagnostics;
using System.Security.Cryptography;
using System.Drawing;
using System.Drawing.Imaging;
using System.Drawing.Drawing2D;

public class ThumbnailHandler : IHttpHandler
{
    private const int DefaultMaxWidth = 240;
    private const int DefaultMaxHeight = 180;
    private const long DefaultQuality = 65;
    private const long DefaultMaxSourceBytes = 52428800;

    private static readonly string[] ImageExtensions = new string[]
    {
        ".jpg", ".jpeg", ".png", ".gif", ".bmp"
    };

    private static readonly string[] VideoExtensions = new string[]
    {
        ".mp4", ".m4v", ".mov", ".avi", ".mkv", ".webm", ".wmv", ".flv"
    };

    private static readonly string[] CoverSuffixes = new string[]
    {
        "", ".thumb", "_thumb", "-thumb", ".cover", "_cover"
    };

    public bool IsReusable
    {
        get { return false; }
    }

    public void ProcessRequest(HttpContext context)
    {
        try
        {
            ProcessCore(context);
        }
        catch (Exception ex)
        {
            try
            {
                context.Response.Clear();
                if (context.Request.QueryString["debug"] == "1")
                {
                    context.Response.ContentType = "text/plain; charset=utf-8";
                    context.Response.Write("Thumbnail handler error:\r\n" + ex.ToString());
                }
                else
                {
                    ServePlaceholder(context, DefaultMaxWidth, DefaultMaxHeight);
                }
            }
            catch
            {
                // Nothing else can be sent.
            }
        }
    }

    private static void ProcessCore(HttpContext context)
    {
        if (context.Request.QueryString["debug"] == "1")
        {
            ServeDebug(context);
            return;
        }

        int maxWidth = GetIntSetting("ThumbnailMaxWidth", DefaultMaxWidth, 64, 640);
        int maxHeight = GetIntSetting("ThumbnailMaxHeight", DefaultMaxHeight, 48, 480);
        long quality = GetLongSetting("ThumbnailQuality", DefaultQuality, 20L, 95L);
        long maxSourceBytes = GetLongSetting("ThumbnailMaxSourceBytes", DefaultMaxSourceBytes, 1048576L, 536870912L);
        bool useFfmpeg = GetBoolSetting("ThumbnailUseFfmpeg", false);
        string ffmpegPath = GetStringSetting("ThumbnailFfmpegPath", "ffmpeg");
        double seekSeconds = GetDoubleSetting("ThumbnailSeekSeconds", 1.0);

        string relative = NormalizeRelativePath(context.Request.QueryString["path"]);
        if (relative == null)
        {
            ServePlaceholder(context, maxWidth, maxHeight);
            return;
        }

        string root = GetHandlerRoot(context);
        bool responded = false;

        try
        {
            string physical = Path.GetFullPath(Path.Combine(root, relative.Replace('/', Path.DirectorySeparatorChar)));
            if (!physical.StartsWith(root, StringComparison.OrdinalIgnoreCase) || !File.Exists(physical))
            {
                ServePlaceholder(context, maxWidth, maxHeight);
                return;
            }

            string extension = Path.GetExtension(physical).ToLowerInvariant();
            string source = null;
            bool isTempFrame = false;

            if (IsIn(ImageExtensions, extension))
            {
                source = new FileInfo(physical).Length <= maxSourceBytes ? physical : null;
            }
            else if (IsIn(VideoExtensions, extension))
            {
                source = FindCover(physical, root);
                if (source == null && useFfmpeg)
                {
                    source = ExtractFrame(physical, root, ffmpegPath, seekSeconds);
                    isTempFrame = source != null;
                }
            }

            if (source == null || new FileInfo(source).Length > maxSourceBytes)
            {
                if (isTempFrame)
                {
                    TryDelete(source);
                }
                ServePlaceholder(context, maxWidth, maxHeight);
                return;
            }

            FileInfo sourceInfo = new FileInfo(source);
            string key = relative.ToLowerInvariant() + "|" + sourceInfo.LastWriteTimeUtc.Ticks +
                         "|" + sourceInfo.Length + "|" + maxWidth + "x" + maxHeight + "|" + quality;
            string cacheFileName = Hash(key) + ".jpg";
            string cacheDir = Path.Combine(root, "App_Data", "ThumbCache") + Path.DirectorySeparatorChar;
            string cacheFile = Path.Combine(cacheDir, cacheFileName);

            // First request creates the cache directory. Failure is not fatal.
            try
            {
                if (!Directory.Exists(cacheDir))
                {
                    Directory.CreateDirectory(cacheDir);
                }
            }
            catch
            {
                // App_Data may be read-only; in-memory thumbnails still work.
            }

            if (File.Exists(cacheFile))
            {
                if (isTempFrame)
                {
                    TryDelete(source);
                }
                responded = true;
                ServeJpeg(context, File.ReadAllBytes(cacheFile));
                return;
            }

            byte[] bytes = BuildThumbnail(source, maxWidth, maxHeight, quality);
            if (isTempFrame)
            {
                TryDelete(source);
            }

            try
            {
                File.WriteAllBytes(cacheFile, bytes);
            }
            catch
            {
                // App_Data may be read-only; the in-memory result is still served.
            }

            responded = true;
            ServeJpeg(context, bytes);
        }
        catch
        {
            if (!responded)
            {
                ServePlaceholder(context, maxWidth, maxHeight);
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

    private static byte[] BuildThumbnail(string source, int maxWidth, int maxHeight, long quality)
    {
        using (Image original = Image.FromFile(source))
        using (Bitmap bitmap = new Bitmap(maxWidth, maxHeight, PixelFormat.Format24bppRgb))
        {
            int width = original.Width;
            int height = original.Height;
            if (width > maxWidth || height > maxHeight)
            {
                double ratio = Math.Min((double)maxWidth / width, (double)maxHeight / height);
                width = Math.Max(1, (int)Math.Round(width * ratio));
                height = Math.Max(1, (int)Math.Round(height * ratio));
            }

            using (Graphics graphics = Graphics.FromImage(bitmap))
            {
                graphics.Clear(Color.White);
                graphics.InterpolationMode = InterpolationMode.HighQualityBicubic;
                graphics.CompositingQuality = CompositingQuality.HighQuality;
                graphics.SmoothingMode = SmoothingMode.HighQuality;
                graphics.PixelOffsetMode = PixelOffsetMode.HighQuality;
                graphics.DrawImage(original, new Rectangle(0, 0, width, height),
                    new Rectangle(0, 0, original.Width, original.Height), GraphicsUnit.Pixel);
            }

            using (Bitmap cropped = new Bitmap(width, height, PixelFormat.Format24bppRgb))
            {
                using (Graphics g = Graphics.FromImage(cropped))
                {
                    g.DrawImage(bitmap, 0, 0);
                }

                ImageCodecInfo codec = GetJpegCodec();
                using (EncoderParameters parameters = new EncoderParameters(1))
                {
                    parameters.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, quality);
                    using (MemoryStream stream = new MemoryStream())
                    {
                        cropped.Save(stream, codec, parameters);
                        return stream.ToArray();
                    }
                }
            }
        }
    }

    private static ImageCodecInfo GetJpegCodec()
    {
        ImageCodecInfo[] codecs = ImageCodecInfo.GetImageEncoders();
        foreach (ImageCodecInfo codec in codecs)
        {
            if (codec.MimeType == "image/jpeg")
            {
                return codec;
            }
        }
        return null;
    }

    private static string FindCover(string videoPath, string root)
    {
        string directory = Path.GetDirectoryName(videoPath);
        string baseName = Path.GetFileNameWithoutExtension(videoPath);
        string fullName = Path.GetFileName(videoPath);

        string[] searchDirs = new string[] { directory, Path.Combine(directory, "_thumbs"), Path.Combine(directory, "thumbs") };
        string[] nameBases = new string[] { baseName, fullName };
        foreach (string searchDir in searchDirs)
        {
            if (!Directory.Exists(searchDir) || !searchDir.StartsWith(root, StringComparison.OrdinalIgnoreCase))
            {
                continue;
            }

            foreach (string nameBase in nameBases)
            {
                foreach (string suffix in CoverSuffixes)
                {
                    foreach (string extension in new string[] { ".jpg", ".jpeg", ".png" })
                    {
                        string candidate = Path.Combine(searchDir, nameBase + suffix + extension);
                        if (File.Exists(candidate))
                        {
                            return candidate;
                        }
                    }
                }
            }
        }
        return null;
    }

    private static string ExtractFrame(string videoPath, string root, string ffmpegPath, double seekSeconds)
    {
        string cacheDir = Path.Combine(root, "App_Data", "ThumbCache");
        string tempPath = Path.Combine(cacheDir, "frame_" + Guid.NewGuid().ToString("N") + ".jpg");

        try
        {
            if (!Directory.Exists(cacheDir))
            {
                Directory.CreateDirectory(cacheDir);
            }

            ProcessStartInfo start = new ProcessStartInfo();
            start.FileName = ffmpegPath;
            start.Arguments = "-loglevel error -y -ss " + seekSeconds.ToString(System.Globalization.CultureInfo.InvariantCulture) +
                              " -i \"" + videoPath + "\" -frames:v 1 \"" + tempPath + "\"";
            start.UseShellExecute = false;
            start.CreateNoWindow = true;
            start.RedirectStandardError = true;

            using (Process process = Process.Start(start))
            {
                process.StandardError.ReadToEnd();
                bool exited = process.WaitForExit(10000);
                if (!exited)
                {
                    try { process.Kill(); } catch { }
                }
                if (process.HasExited && process.ExitCode == 0 && File.Exists(tempPath))
                {
                    return tempPath;
                }
            }
        }
        catch
        {
            // ffmpeg not available or failed; fall back to the placeholder.
        }

        TryDelete(tempPath);
        return null;
    }

    private static void TryDelete(string path)
    {
        try
        {
            if (File.Exists(path))
            {
                File.Delete(path);
            }
        }
        catch
        {
            // Ignore cleanup errors.
        }
    }

    private static void ServeJpeg(HttpContext context, byte[] bytes)
    {
        HttpResponse response = context.Response;
        response.ContentType = "image/jpeg";
        response.Cache.SetCacheability(HttpCacheability.Public);
        response.Cache.SetMaxAge(new TimeSpan(1, 0, 0, 0));
        response.AddHeader("X-Content-Type-Options", "nosniff");
        response.BinaryWrite(bytes);
    }

    private static void ServePlaceholder(HttpContext context, int maxWidth, int maxHeight)
    {
        int width = Math.Min(maxWidth, 240);
        int height = Math.Min(maxHeight, 180);
        string svg = "<?xml version=\"1.0\" encoding=\"utf-8\"?>" +
                     "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" + width + "\" height=\"" + height + "\" viewBox=\"0 0 " + width + " " + height + "\">" +
                     "<rect width=\"100%\" height=\"100%\" fill=\"#eef2f6\"/>" +
                     "<rect x=\"" + (width / 2 - 34) + "\" y=\"" + (height / 2 - 24) + "\" width=\"68\" height=\"48\" rx=\"6\" fill=\"none\" stroke=\"#9aa8b8\" stroke-width=\"3\"/>" +
                     "<circle cx=\"" + (width / 2 - 16) + "\" cy=\"" + (height / 2 - 9) + "\" r=\"6\" fill=\"#9aa8b8\"/>" +
                     "<path d=\"M" + (width / 2 - 28) + " " + (height / 2 + 17) + " L" + (width / 2 - 8) + " " + (height / 2 - 2) +
                     " L" + (width / 2 + 2) + " " + (height / 2 + 8) + " L" + (width / 2 + 16) + " " + (height / 2 - 6) +
                     " L" + (width / 2 + 30) + " " + (height / 2 + 17) + " Z\" fill=\"#9aa8b8\"/>" +
                     "</svg>";

        HttpResponse response = context.Response;
        response.ContentType = "image/svg+xml";
        response.Cache.SetCacheability(HttpCacheability.Public);
        response.Cache.SetMaxAge(new TimeSpan(1, 0, 0, 0));
        response.AddHeader("X-Content-Type-Options", "nosniff");
        response.Write(svg);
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
            if (part == ".." || part.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0)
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

    private static bool IsIn(string[] values, string value)
    {
        foreach (string item in values)
        {
            if (item == value)
            {
                return true;
            }
        }
        return false;
    }

    private static string Hash(string value)
    {
        using (SHA1 sha = SHA1.Create())
        {
            byte[] bytes = sha.ComputeHash(Encoding.UTF8.GetBytes(value));
            StringBuilder builder = new StringBuilder(bytes.Length * 2);
            foreach (byte item in bytes)
            {
                builder.Append(item.ToString("x2"));
            }
            return builder.ToString();
        }
    }

    private static int GetIntSetting(string name, int fallback, int min, int max)
    {
        int value;
        if (!int.TryParse(GetStringSetting(name, null), out value))
        {
            value = fallback;
        }
        return Math.Max(min, Math.Min(max, value));
    }

    private static long GetLongSetting(string name, long fallback, long min, long max)
    {
        long value;
        if (!long.TryParse(GetStringSetting(name, null), out value))
        {
            value = fallback;
        }
        return Math.Max(min, Math.Min(max, value));
    }

    private static double GetDoubleSetting(string name, double fallback)
    {
        double value;
        if (!double.TryParse(GetStringSetting(name, null), System.Globalization.NumberStyles.Float,
                System.Globalization.CultureInfo.InvariantCulture, out value))
        {
            value = fallback;
        }
        return value < 0 ? 0 : value;
    }

    private static bool GetBoolSetting(string name, bool fallback)
    {
        string value = GetStringSetting(name, null);
        if (string.IsNullOrEmpty(value))
        {
            return fallback;
        }
        return string.Equals(value, "true", StringComparison.OrdinalIgnoreCase) || value == "1";
    }

    private static string GetStringSetting(string name, string fallback)
    {
        try
        {
            string value = WebConfigurationManager.AppSettings[name];
            return string.IsNullOrEmpty(value) ? fallback : value.Trim();
        }
        catch
        {
            return fallback;
        }
    }

    private static void ServeDebug(HttpContext context)
    {
        StringBuilder text = new StringBuilder();
        text.AppendLine("Thumbnail handler diagnostic");
        text.AppendLine("CLR: " + Environment.Version);
        text.AppendLine("Request.FilePath: " + context.Request.FilePath);

        string root = null;
        try
        {
            root = GetHandlerRoot(context);
            text.AppendLine("Handler root: " + root);
        }
        catch (Exception ex)
        {
            text.AppendLine("Handler root ERROR: " + ex.Message);
        }

        string relative = NormalizeRelativePath(context.Request.QueryString["path"]);
        text.AppendLine("Normalized path: " + (relative ?? "<null>"));

        if (root != null && relative != null)
        {
            try
            {
                string physical = Path.GetFullPath(Path.Combine(root, relative.Replace('/', Path.DirectorySeparatorChar)));
                text.AppendLine("Physical path: " + physical);
                text.AppendLine("File exists: " + File.Exists(physical));
            }
            catch (Exception ex)
            {
                text.AppendLine("Physical path ERROR: " + ex.Message);
            }
        }

        if (root != null)
        {
            string cacheDir = Path.Combine(root, "App_Data", "ThumbCache");
            text.AppendLine("Cache dir: " + cacheDir);
            try
            {
                if (!Directory.Exists(cacheDir))
                {
                    Directory.CreateDirectory(cacheDir);
                }
                text.AppendLine("Cache dir writable: " + Directory.Exists(cacheDir));
            }
            catch (Exception ex)
            {
                text.AppendLine("Cache dir ERROR: " + ex.Message);
            }
        }

        try
        {
            ImageCodecInfo[] codecs = ImageCodecInfo.GetImageEncoders();
            text.AppendLine("Image codec count: " + (codecs == null ? 0 : codecs.Length));
        }
        catch (Exception ex)
        {
            text.AppendLine("Image codec ERROR: " + ex.Message);
        }

        try
        {
            using (Bitmap bitmap = new Bitmap(2, 2))
            using (MemoryStream stream = new MemoryStream())
            {
                bitmap.Save(stream, ImageFormat.Jpeg);
                text.AppendLine("System.Drawing JPEG test: OK (" + stream.Length + " bytes)");
            }
        }
        catch (Exception ex)
        {
            text.AppendLine("System.Drawing JPEG test ERROR: " + ex.Message);
        }

        try
        {
            text.AppendLine("AppSettings ThumbnailMaxWidth: " + GetStringSetting("ThumbnailMaxWidth", "<unset>"));
            text.AppendLine("AppSettings ThumbnailUseFfmpeg: " + GetStringSetting("ThumbnailUseFfmpeg", "<unset>"));
        }
        catch (Exception ex)
        {
            text.AppendLine("AppSettings ERROR: " + ex.Message);
        }

        context.Response.ContentType = "text/plain; charset=utf-8";
        context.Response.Cache.SetCacheability(HttpCacheability.NoCache);
        context.Response.Write(text.ToString());
    }
}
