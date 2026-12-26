using Microsoft.Web.WebView2.Core;
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net.Http;
using System.Runtime.InteropServices.WindowsRuntime;
using System.Text;
using System.Threading.Tasks;
using Windows.Storage.Streams;

namespace DRIFT.Windows;

/// <summary>
/// WebView2 enforces browser CORS for https://drift.local. IPTV providers
/// rarely send Access-Control-Allow-Origin, so playlist, Xtream and media
/// requests are fetched with the native HttpClient and returned to the page.
/// </summary>
internal static class DriftHttpProxy
{
    private const string AppOrigin = "https://drift.local";
    private static readonly HttpClient Client = CreateClient();
    private static readonly HashSet<string> HopByHopHeaders = new(StringComparer.OrdinalIgnoreCase)
    {
        "Connection", "Keep-Alive", "Proxy-Authenticate", "Proxy-Authorization",
        "TE", "Trailers", "Transfer-Encoding", "Upgrade", "Host", "Content-Length",
        "Origin", "Referer",
    };

    public static void Attach(CoreWebView2 webView)
    {
        webView.AddWebResourceRequestedFilter("*", CoreWebView2WebResourceContext.All);
        webView.WebResourceRequested += (_, args) => OnWebResourceRequested(webView, args);
    }

    private static HttpClient CreateClient()
    {
        var handler = new HttpClientHandler
        {
            AllowAutoRedirect = true,
            UseCookies = false,
        };
        return new HttpClient(handler)
        {
            Timeout = TimeSpan.FromMinutes(5),
        };
    }

    private static bool ShouldProxy(string? uriText)
    {
        if (!Uri.TryCreate(uriText, UriKind.Absolute, out var uri)) return false;
        if (uri.Scheme != Uri.UriSchemeHttp && uri.Scheme != Uri.UriSchemeHttps) return false;
        return !string.Equals(uri.Host, "drift.local", StringComparison.OrdinalIgnoreCase);
    }

    private static async void OnWebResourceRequested(CoreWebView2 webView, CoreWebView2WebResourceRequestedEventArgs args)
    {
        if (!ShouldProxy(args.Request.Uri)) return;

        var deferral = args.GetDeferral();
        try
        {
            if (string.Equals(args.Request.Method, "OPTIONS", StringComparison.OrdinalIgnoreCase))
            {
                args.Response = await CreateResponse(webView, 204, "No Content", Array.Empty<byte>(), "text/plain", null);
                return;
            }

            using var request = new HttpRequestMessage(new HttpMethod(args.Request.Method), args.Request.Uri);
            foreach (var header in args.Request.Headers)
            {
                if (HopByHopHeaders.Contains(header.Key)) continue;
                if (!request.Headers.TryAddWithoutValidation(header.Key, header.Value) && request.Content != null)
                    request.Content.Headers.TryAddWithoutValidation(header.Key, header.Value);
            }

            if (args.Request.Content != null)
            {
                using var body = args.Request.Content.AsStreamForRead();
                using var copy = new MemoryStream();
                await body.CopyToAsync(copy);
                request.Content = new ByteArrayContent(copy.ToArray());
                foreach (var header in args.Request.Headers)
                {
                    if (header.Key.StartsWith("Content-", StringComparison.OrdinalIgnoreCase))
                        request.Content.Headers.TryAddWithoutValidation(header.Key, header.Value);
                }
            }

            using var response = await Client.SendAsync(request, HttpCompletionOption.ResponseContentRead);
            var payload = await response.Content.ReadAsByteArrayAsync();
            var contentType = response.Content.Headers.ContentType?.ToString() ?? "application/octet-stream";
            args.Response = await CreateResponse(
                webView,
                (int)response.StatusCode,
                string.IsNullOrWhiteSpace(response.ReasonPhrase) ? "OK" : response.ReasonPhrase,
                payload,
                contentType,
                response);
        }
        catch
        {
            var message = Encoding.UTF8.GetBytes("The Windows host could not reach this provider.");
            args.Response = await CreateResponse(webView, 502, "Bad Gateway", message, "text/plain", null);
        }
        finally
        {
            deferral.Complete();
        }
    }

    private static async Task<CoreWebView2WebResourceResponse> CreateResponse(
        CoreWebView2 webView,
        int status,
        string reason,
        byte[] payload,
        string contentType,
        HttpResponseMessage? providerResponse)
    {
        var headers = new StringBuilder();
        headers.Append("Access-Control-Allow-Origin: ").Append(AppOrigin).Append('\n');
        headers.Append("Access-Control-Allow-Methods: GET, POST, HEAD, OPTIONS\n");
        headers.Append("Access-Control-Allow-Headers: *\n");
        headers.Append("Access-Control-Expose-Headers: *\n");
        headers.Append("Content-Type: ").Append(contentType).Append('\n');
        if (providerResponse != null)
        {
            foreach (var header in providerResponse.Headers.Concat(providerResponse.Content.Headers))
            {
                if (HopByHopHeaders.Contains(header.Key)) continue;
                if (header.Key.Equals("Content-Type", StringComparison.OrdinalIgnoreCase)) continue;
                if (header.Key.StartsWith("Access-Control-", StringComparison.OrdinalIgnoreCase)) continue;
                headers.Append(header.Key).Append(": ").Append(string.Join(", ", header.Value)).Append('\n');
            }
        }

        return webView.Environment.CreateWebResourceResponse(
            await ToRandomAccessStream(payload),
            status,
            reason,
            headers.ToString());
    }

    private static async Task<IRandomAccessStream> ToRandomAccessStream(byte[] payload)
    {
        var stream = new InMemoryRandomAccessStream();
        if (payload.Length > 0)
        {
            var writer = new DataWriter(stream);
            writer.WriteBytes(payload);
            await writer.StoreAsync();
            writer.DetachStream();
        }
        stream.Seek(0);
        return stream;
    }
}
