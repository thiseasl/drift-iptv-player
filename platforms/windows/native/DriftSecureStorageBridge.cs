using System;
using System.Runtime.InteropServices;

namespace DRIFT.Windows;

/// <summary>
/// Narrow WebView2 bridge for the app's own origin-scoped licensing storage.
/// Values are stored in the signed-in Windows user's Credential Manager vault.
/// </summary>
[ComVisible(true)]
[ClassInterface(ClassInterfaceType.AutoDual)]
public sealed class DriftSecureStorageBridge
{
    public string? Read(string key)
    {
        return WindowsCredentialVault.Read(key)?.Password;
    }

    public void Save(string key, string value)
    {
        WindowsCredentialVault.Save(key, "DRIFT", value);
    }

    public void Delete(string key)
    {
        WindowsCredentialVault.Delete(key);
    }
}
