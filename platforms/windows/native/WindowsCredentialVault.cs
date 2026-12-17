using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;

namespace DRIFT.Windows;

/// <summary>
/// Stores provider secrets in the signed-in Windows user's Credential Manager vault.
/// Windows protects generic credentials at rest; callers must never log returned values.
/// </summary>
internal static class WindowsCredentialVault
{
    private const uint GenericCredential = 1;
    private const uint PersistLocalMachine = 2;
    private const int ErrorNotFound = 1168;
    private const string TargetPrefix = "DRIFT/";

    public static void Save(string accountKey, string username, string password)
    {
        var target = TargetName(accountKey);
        ArgumentException.ThrowIfNullOrWhiteSpace(username);
        ArgumentNullException.ThrowIfNull(password);

        byte[] secret = Encoding.Unicode.GetBytes(password);
        if (secret.Length > 5 * 512)
        {
            CryptographicOperations.ZeroMemory(secret);
            throw new ArgumentOutOfRangeException(nameof(password), "Credential exceeds the Windows generic credential size limit.");
        }

        try
        {
            var credential = new NativeCredential
            {
                Type = GenericCredential,
                TargetName = target,
                Comment = "DRIFT IPTV provider credentials",
                CredentialBlobSize = (uint)secret.Length,
                CredentialBlob = Marshal.AllocHGlobal(Math.Max(1, secret.Length)),
                Persist = PersistLocalMachine,
                UserName = username
            };

            try
            {
                Marshal.Copy(secret, 0, credential.CredentialBlob, secret.Length);
                if (!CredWrite(ref credential, 0))
                    throw new Win32Exception(Marshal.GetLastWin32Error(), "Windows Credential Manager could not save the provider credentials.");
            }
            finally
            {
                if (credential.CredentialBlob != IntPtr.Zero)
                {
                    ZeroMemory(credential.CredentialBlob, secret.Length);
                    Marshal.FreeHGlobal(credential.CredentialBlob);
                }
            }
        }
        finally
        {
            CryptographicOperations.ZeroMemory(secret);
        }
    }

    public static (string Username, string Password)? Read(string accountKey)
    {
        var target = TargetName(accountKey);
        if (!CredRead(target, GenericCredential, 0, out var credentialPointer))
        {
            var error = Marshal.GetLastWin32Error();
            if (error == ErrorNotFound) return null;
            throw new Win32Exception(error, "Windows Credential Manager could not read the provider credentials.");
        }

        try
        {
            var credential = Marshal.PtrToStructure<NativeCredential>(credentialPointer);
            if (credential.CredentialBlobSize > 5 * 512 || credential.CredentialBlobSize % 2 != 0)
                throw new InvalidOperationException("The stored provider credential has an invalid size.");

            var secret = new byte[checked((int)credential.CredentialBlobSize)];
            try
            {
                if (secret.Length > 0) Marshal.Copy(credential.CredentialBlob, secret, 0, secret.Length);
                return (credential.UserName ?? string.Empty, Encoding.Unicode.GetString(secret));
            }
            finally
            {
                CryptographicOperations.ZeroMemory(secret);
            }
        }
        finally
        {
            CredFree(credentialPointer);
        }
    }

    public static void Delete(string accountKey)
    {
        var target = TargetName(accountKey);
        if (CredDelete(target, GenericCredential, 0)) return;
        var error = Marshal.GetLastWin32Error();
        if (error != ErrorNotFound)
            throw new Win32Exception(error, "Windows Credential Manager could not delete the provider credentials.");
    }

    private static string TargetName(string accountKey)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(accountKey);
        if (accountKey.Length > 200 || accountKey.IndexOfAny(['\\', '/', '\0']) >= 0)
            throw new ArgumentException("Credential account keys must be short identifiers without path separators.", nameof(accountKey));
        return TargetPrefix + accountKey;
    }

    private static void ZeroMemory(IntPtr address, int length)
    {
        for (var offset = 0; offset < length; offset++) Marshal.WriteByte(address, offset, 0);
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct NativeCredential
    {
        public uint Flags;
        public uint Type;
        [MarshalAs(UnmanagedType.LPWStr)] public string TargetName;
        [MarshalAs(UnmanagedType.LPWStr)] public string? Comment;
        public System.Runtime.InteropServices.ComTypes.FILETIME LastWritten;
        public uint CredentialBlobSize;
        public IntPtr CredentialBlob;
        public uint Persist;
        public uint AttributeCount;
        public IntPtr Attributes;
        public IntPtr TargetAlias;
        [MarshalAs(UnmanagedType.LPWStr)] public string? UserName;
    }

    [DllImport("advapi32.dll", EntryPoint = "CredWriteW", CharSet = CharSet.Unicode, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CredWrite(ref NativeCredential credential, uint flags);

    [DllImport("advapi32.dll", EntryPoint = "CredReadW", CharSet = CharSet.Unicode, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CredRead(string target, uint type, uint flags, out IntPtr credential);

    [DllImport("advapi32.dll", EntryPoint = "CredDeleteW", CharSet = CharSet.Unicode, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CredDelete(string target, uint type, uint flags);

    [DllImport("advapi32.dll", EntryPoint = "CredFree", SetLastError = false)]
    private static extern void CredFree(IntPtr buffer);
}
