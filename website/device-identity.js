(function (root) {
  const DEVICE_ID_PATTERN = /^DRFT-[A-F0-9]{4}(?:-[A-F0-9]{4}){5}$/;
  const PLACEHOLDER_MACS = new Set([
    "00:00:00:00:00:00",
    "FF:FF:FF:FF:FF:FF",
    "02:00:00:00:00:00",
  ]);

  function normalizeDeviceId(value) {
    return String(value || "").trim().toUpperCase();
  }

  function isDeviceId(value) {
    return DEVICE_ID_PATTERN.test(normalizeDeviceId(value));
  }

  function normalizeMac(value) {
    const raw = String(value || "").trim().toUpperCase().replace(/[^0-9A-F]/g, "");
    if (raw.length !== 12) return "";
    return raw.match(/.{2}/g).join(":");
  }

  function isPlaceholderMac(value) {
    const mac = normalizeMac(value);
    return Boolean(mac) && PLACEHOLDER_MACS.has(mac);
  }

  function isRealMac(value) {
    const mac = normalizeMac(value);
    if (!mac || PLACEHOLDER_MACS.has(mac)) return false;
    const firstOctet = Number.parseInt(mac.slice(0, 2), 16);
    // Multicast addresses are not a device MAC.
    if ((firstOctet & 1) === 1) return false;
    return true;
  }

  function macError(value) {
    const trimmed = String(value || "").trim();
    if (!trimmed) return "";
    if (!normalizeMac(trimmed)) {
      return "Enter the device MAC in xx:xx:xx:xx:xx:xx format.";
    }
    if (isPlaceholderMac(trimmed) || !isRealMac(trimmed)) {
      return "That MAC is a placeholder or not a usable device address. Enter the MAC shown by the device or app, including a stable app MAC if the hardware MAC is hidden.";
    }
    return "";
  }

  const api = Object.freeze({
    DEVICE_ID_PATTERN,
    normalizeDeviceId,
    isDeviceId,
    normalizeMac,
    isPlaceholderMac,
    isRealMac,
    macError,
  });
  root.DriftDeviceIdentity = api;
  if (typeof module !== "undefined" && module.exports) {
    module.exports = api;
  }
})(typeof window !== "undefined" ? window : globalThis);
