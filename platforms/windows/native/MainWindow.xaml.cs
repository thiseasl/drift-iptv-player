using Microsoft.UI.Windowing;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.Web.WebView2.Core;
using System;
using System.IO;
using System.Linq;
using System.Net.NetworkInformation;
using System.Text.Json;
using Windows.System;

namespace DRIFT.Windows;

public sealed partial class MainWindow : Window
{
    private bool isClosing;

    public MainWindow()
    {
        InitializeComponent();
        AppWindow.Resize(new global::Windows.Graphics.SizeInt32(1280, 720));
        if (AppWindow.Presenter is OverlappedPresenter presenter) presenter.Maximize();
        Closed += (_, _) => DisposeWebView();
        InitializeAsync();
    }

    private async void InitializeAsync()
    {
        try
        {
            await WebView.EnsureCoreWebView2Async();
            if (isClosing) return;

            WebView.CoreWebView2.Settings.AreDevToolsEnabled = false;
            WebView.CoreWebView2.AddHostObjectToScript("driftSecureStorage", new DriftSecureStorageBridge());
            DriftHttpProxy.Attach(WebView.CoreWebView2);
            WebView.CoreWebView2.Settings.AreDefaultContextMenusEnabled = false;
            WebView.CoreWebView2.Settings.IsStatusBarEnabled = false;
            WebView.CoreWebView2.Settings.IsZoomControlEnabled = true;
            WebView.CoreWebView2.Settings.IsPinchZoomEnabled = true;
            WebView.CoreWebView2.WebMessageReceived += OnWebMessageReceived;
            WebView.CoreWebView2.AcceleratorKeyPressed += OnAcceleratorKeyPressed;
            WebView.CoreWebView2.NavigationCompleted += (_, _) => WebView.Focus(FocusState.Programmatic);
            WebView.CoreWebView2.NavigationStarting += (_, args) =>
            {
                if (Uri.TryCreate(args.Uri, UriKind.Absolute, out var uri))
                {
                    args.Cancel = uri.Scheme != Uri.UriSchemeHttps
                        || !string.Equals(uri.Host, "drift.local", StringComparison.OrdinalIgnoreCase);
                }
            };

            var webRoot = Path.Combine(AppContext.BaseDirectory, "Web");
            var indexPath = Path.Combine(webRoot, "index.html");
            if (File.Exists(indexPath))
            {
                WebView.CoreWebView2.SetVirtualHostNameToFolderMapping(
                    "drift.local",
                    webRoot,
                    CoreWebView2HostResourceAccessKind.Allow);
                WebView.CoreWebView2.Navigate("https://drift.local/index.html");
            }
            else
            {
                NavigateToPackagingError();
            }
        }
        catch
        {
            if (!isClosing) NavigateToPackagingError();
        }
    }

    private void OnAcceleratorKeyPressed(object? sender, CoreWebView2AcceleratorKeyPressedEventArgs args)
    {
        if (args.KeyEventKind != CoreWebView2KeyEventKind.KeyDown) return;
        if (args.VirtualKey == (uint)VirtualKey.F11)
        {
            ToggleFullscreen();
            args.Handled = true;
        }
    }

    private void ToggleFullscreen()
    {
        var presenter = AppWindow.Presenter;
        AppWindow.SetPresenter(
            presenter.Kind == AppWindowPresenterKind.FullScreen
                ? AppWindowPresenterKind.Overlapped
                : AppWindowPresenterKind.FullScreen);
    }

    private void OnWebMessageReceived(object? sender, CoreWebView2WebMessageReceivedEventArgs args)
    {
        if (!Uri.TryCreate(args.Source, UriKind.Absolute, out var source)
            || source.Scheme != Uri.UriSchemeHttps
            || !string.Equals(source.Host, "drift.local", StringComparison.OrdinalIgnoreCase)
            || source.Port != 443)
            return;

        string requestId = string.Empty;
        try
        {
            var messageText = args.TryGetWebMessageAsString();
            if (string.IsNullOrWhiteSpace(messageText) || messageText.Length > 16_384)
                return;
            using var message = JsonDocument.Parse(messageText);
            var root = message.RootElement;
            requestId = root.TryGetProperty("requestId", out var requestIdValue)
                ? requestIdValue.GetString() ?? string.Empty
                : string.Empty;
            var operation = root.TryGetProperty("operation", out var operationValue)
                ? operationValue.GetString()
                : null;
            var accountKey = root.TryGetProperty("accountKey", out var keyValue)
                ? keyValue.GetString() ?? string.Empty
                : string.Empty;

            if (string.IsNullOrWhiteSpace(requestId) || requestId.Length > 100)
                return;

            if (operation == "exit")
            {
                Close();
                return;
            }

            object response = operation switch
            {
                "save" => SaveCredential(root, accountKey, requestId),
                "read" => ReadCredential(accountKey, requestId),
                "delete" => DeleteCredential(accountKey, requestId),
                "mac" => ReadHardwareMac(requestId),
                _ => new { requestId, ok = false, error = "Unsupported credential operation." }
            };
            WebView.CoreWebView2.PostWebMessageAsJson(JsonSerializer.Serialize(response));
        }
        catch
        {
            if (!isClosing && !string.IsNullOrWhiteSpace(requestId))
                WebView.CoreWebView2.PostWebMessageAsJson(JsonSerializer.Serialize(new
                {
                    requestId,
                    ok = false,
                    error = "Credential operation failed."
                }));
        }
    }

    private static object ReadHardwareMac(string requestId)
    {
        try
        {
            var adapter = NetworkInterface.GetAllNetworkInterfaces()
                .Where(item => item.OperationalStatus == OperationalStatus.Up
                    && item.NetworkInterfaceType != NetworkInterfaceType.Loopback
                    && item.NetworkInterfaceType != NetworkInterfaceType.Tunnel)
                .Select(item => item.GetPhysicalAddress()?.GetAddressBytes() ?? Array.Empty<byte>())
                .FirstOrDefault(IsHardwareMac);
            if (adapter is null) return new { requestId, ok = true, mac = (string?)null };
            return new { requestId, ok = true, mac = string.Join(":", adapter.Select(value => value.ToString("X2"))) };
        }
        catch
        {
            return new { requestId, ok = true, mac = (string?)null };
        }
    }

    private static bool IsHardwareMac(byte[] bytes)
    {
        if (bytes.Length != 6) return false;
        if (bytes.All(value => value == 0) || bytes.All(value => value == 0xFF)) return false;
        if (bytes[0] == 0x02 && bytes.Skip(1).All(value => value == 0)) return false;
        var multicast = (bytes[0] & 0x01) != 0;
        var locallyAdministered = (bytes[0] & 0x02) != 0;
        return !multicast && !locallyAdministered;
    }

    private static object SaveCredential(JsonElement root, string accountKey, string requestId)
    {
        var username = root.TryGetProperty("username", out var usernameValue)
            ? usernameValue.GetString() ?? string.Empty
            : string.Empty;
        var password = root.TryGetProperty("password", out var passwordValue)
            ? passwordValue.GetString() ?? string.Empty
            : string.Empty;
        WindowsCredentialVault.Save(accountKey, username, password);
        return new { requestId, ok = true };
    }

    private static object ReadCredential(string accountKey, string requestId)
    {
        var credential = WindowsCredentialVault.Read(accountKey);
        return credential is null
            ? new { requestId, ok = true, username = (string?)null, password = (string?)null }
            : new { requestId, ok = true, username = credential.Value.Username, password = credential.Value.Password };
    }

    private static object DeleteCredential(string accountKey, string requestId)
    {
        WindowsCredentialVault.Delete(accountKey);
        return new { requestId, ok = true };
    }

    private void NavigateToPackagingError()
    {
        if (isClosing) return;
        WebView.NavigateToString("""
            <!doctype html><html><body style="background:#050716;color:white;font-family:sans-serif;padding:32px">
            <h1>DRIFT could not start</h1>
            <p>The application bundle or WebView2 Runtime is unavailable. Reinstall DRIFT and Microsoft Edge WebView2 Runtime.</p>
            </body></html>
            """);
    }

    private void DisposeWebView()
    {
        isClosing = true;
        try
        {
            WebView.Close();
        }
        catch
        {
            // WebView2 may not have initialized; there is no resource to dispose.
        }
    }
}
