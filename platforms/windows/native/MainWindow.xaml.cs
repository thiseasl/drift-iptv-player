using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.Web.WebView2.Core;
using System;
using System.IO;

namespace DRIFT.Windows;

public sealed partial class MainWindow : Window
{
    private bool isClosing;

    public MainWindow()
    {
        InitializeComponent();
        AppWindow.Resize(new global::Windows.Graphics.SizeInt32(1280, 720));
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
            WebView.CoreWebView2.Settings.AreDefaultContextMenusEnabled = false;
            WebView.CoreWebView2.Settings.IsStatusBarEnabled = false;
            WebView.CoreWebView2.Settings.IsZoomControlEnabled = true;
            WebView.CoreWebView2.Settings.IsPinchZoomEnabled = true;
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
