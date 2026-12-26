(() => {
  const config = window.DRIFT_CONFIG || {};
  const root = String(config.supabaseUrl || "").replace(/\/$/, "");
  const anonKey = config.supabaseAnonKey || "";
  const websiteCheckoutEnabled = config.websiteCheckoutEnabled === true;
  const checkoutDisabled = document.getElementById("checkout-disabled");
  const deviceForm = document.getElementById("device-form");
  const deviceEntry = document.getElementById("device-entry");
  const plans = document.getElementById("plans");
  const success = document.getElementById("success");
  const deviceLabel = document.getElementById("device-label");
  const deviceSummary = document.getElementById("device-summary");
  const deviceMacInput = document.getElementById("device-mac");
  const deviceMacDisplay = document.getElementById("device-mac-display");
  const error = document.getElementById("error");
  const status = document.getElementById("activation-status");
  const identity = window.DriftDeviceIdentity;
  const deviceIdPattern = /^DRFT-[A-F0-9]{4}(?:-[A-F0-9]{4}){5}$/;
  const macStorageKey = "drift.activation.mac";
  let pairingToken = new URLSearchParams(location.search).get("token") || "";
  let pollHandle = null;
  let currentMac = "";

  if (!deviceForm || !deviceEntry || !plans || !success || !checkoutDisabled || !deviceLabel || !deviceSummary || !deviceMacInput || !deviceMacDisplay || !error || !status || !identity) {
    return;
  }

  function showError(message) {
    error.textContent = message;
    error.hidden = false;
  }
  function clearError() {
    error.textContent = "";
    error.hidden = true;
  }
  async function callFunction(name, payload) {
    return window.DriftActivationApi.callFunction(root, anonKey, name, payload);
  }
  function rememberPairingToken(token) {
    pairingToken = token;
    const next = new URL(location.href);
    next.searchParams.set("token", token);
    history.replaceState({}, "", next.pathname + next.search + next.hash);
  }
  function rememberedMac() {
    const fromQuery = identity.normalizeMac(new URLSearchParams(location.search).get("mac") || "");
    if (identity.isRealMac(fromQuery)) return fromQuery;
    const fromInput = identity.normalizeMac(deviceMacInput.value);
    if (identity.isRealMac(fromInput)) return fromInput;
    try {
      const stored = identity.normalizeMac(sessionStorage.getItem(macStorageKey) || "");
      if (identity.isRealMac(stored)) return stored;
    } catch {
      // Ignore storage access errors; the form still requires a typed MAC.
    }
    return currentMac;
  }
  function rememberMac(mac) {
    currentMac = mac;
    deviceMacInput.value = mac;
    try {
      sessionStorage.setItem(macStorageKey, mac);
    } catch {
      // Display still works for this page load.
    }
  }
  function showDeviceSummary(deviceId) {
    const mac = rememberedMac();
    deviceLabel.textContent = deviceId;
    deviceMacDisplay.textContent = mac ? "MAC " + mac : "MAC not provided";
    deviceSummary.hidden = false;
  }
  function setDevice(deviceId) {
    showDeviceSummary(deviceId);
    deviceEntry.hidden = true;
    plans.hidden = !websiteCheckoutEnabled;
    checkoutDisabled.hidden = websiteCheckoutEnabled;
  }
  async function startByDeviceId(deviceId) {
    const result = await callFunction("pairing-start", { deviceId });
    const token = result.token || (result.activationUrl ? new URL(result.activationUrl).searchParams.get("token") : "");
    if (!token) throw new Error("The activation service did not return a pairing token.");
    rememberPairingToken(token);
    setDevice(result.deviceId);
    await loadPairing();
  }
  async function loadPairing() {
    if (!pairingToken) return;
    const result = await callFunction("pairing-inspect", { token: pairingToken });
    setDevice(result.deviceId);
    document.getElementById("manage-subscription-plans").hidden = !result.hasYearlyPurchase;
    document.querySelector('[data-product="drift_premium_yearly"]').hidden = Boolean(result.hasYearlyPurchase);
    const licenceStatus = document.getElementById("licence-status");
    if (licenceStatus) {
      licenceStatus.hidden = false;
      licenceStatus.textContent = result.hasLifetimePurchase
        ? "Licence status: Lifetime Premium is active on this device."
        : result.hasYearlyPurchase
          ? "Licence status: Yearly Premium is linked to this device. Refresh the licence in the app after any billing change."
          : "Licence status: No paid Premium purchase is linked yet. The seven-day trial starts when the app first registers this device.";
    }
    if (result.hasLifetimePurchase) {
      checkoutDisabled.hidden = true;
      plans.hidden = true;
      success.hidden = false;
      success.querySelector("h2").textContent = "Lifetime Premium already active";
      status.textContent = "This DRIFT device already has a lifetime Premium licence. No further purchase is needed.";
      document.getElementById("manage-subscription").hidden = true;
    }
  }
  function createCheckoutAttemptId() {
    if (crypto && typeof crypto.randomUUID === "function") return crypto.randomUUID();
    const bytes = new Uint8Array(16);
    crypto.getRandomValues(bytes);
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    const hex = Array.from(bytes, value => value.toString(16).padStart(2, "0")).join("");
    return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
  }
  async function beginCheckout(productKey, button) {
    clearError();
    if (!websiteCheckoutEnabled) {
      showError("Website purchases are not enabled for this DRIFT distribution.");
      return;
    }
    button.disabled = true;
    button.textContent = "Connecting to secure checkout…";
    try {
      const result = await callFunction("checkout-create", {
        token: pairingToken,
        productKey,
        attemptId: createCheckoutAttemptId()
      });
      if (!result.checkoutUrl || !result.checkoutUrl.startsWith("https://checkout.stripe.com/")) {
        throw new Error("The secure checkout URL was not valid.");
      }
      location.assign(result.checkoutUrl);
    } catch (reason) {
      showError(reason instanceof Error ? reason.message : "Checkout could not be started.");
      button.disabled = false;
      button.textContent = productKey === "drift_premium_yearly" ? "Choose yearly" : "Choose lifetime";
    }
  }
  async function pollActivation() {
    try {
      const result = await callFunction("pairing-status", { token: pairingToken });
      if (result.active) {
        status.textContent = "Premium is active on your DRIFT device. Return to the app and refresh your licence.";
        document.getElementById("manage-subscription").hidden = false;
        if (pollHandle) clearInterval(pollHandle);
      }
    } catch (reason) {
      const message = reason instanceof Error ? reason.message : "";
      if (
        message.includes("pairing_session_expired") ||
        message.includes("pairing_session_not_found")
      ) {
        if (pollHandle) clearInterval(pollHandle);
        showError(
          "This activation link has expired. Enter the DRIFT Device ID again to create a fresh link; you can also refresh the licence in the app.",
        );
        deviceEntry.hidden = false;
        deviceSummary.hidden = true;
        plans.hidden = true;
        success.hidden = true;
      }
      // A temporary network error does not imply a failed purchase.
    }
  }

  document.getElementById("manage-subscription-plans").addEventListener("click", async event => {
    const button = event.currentTarget;
    button.disabled = true;
    try {
      const result = await callFunction("billing-portal", { token: pairingToken });
      if (!result.portalUrl || !result.portalUrl.startsWith("https://billing.stripe.com/")) {
        throw new Error("The subscription management URL was not valid.");
      }
      location.assign(result.portalUrl);
    } catch (reason) {
      showError(reason instanceof Error ? reason.message : "Subscription management is unavailable.");
      button.disabled = false;
    }
  });

  document.getElementById("manage-subscription").addEventListener("click", async event => {
    const button = event.currentTarget;
    button.disabled = true;
    try {
      const result = await callFunction("billing-portal", { token: pairingToken });
      if (!result.portalUrl || !result.portalUrl.startsWith("https://billing.stripe.com/")) {
        throw new Error("The subscription management URL was not valid.");
      }
      location.assign(result.portalUrl);
    } catch (reason) {
      showError(reason instanceof Error ? reason.message : "Subscription management is unavailable.");
      button.disabled = false;
    }
  });

  deviceForm.addEventListener("submit", async event => {
    event.preventDefault();
    clearError();
    const button = document.getElementById("connect-device");
    const deviceId = document.getElementById("device-id").value.trim().toUpperCase();
    if (!deviceIdPattern.test(deviceId)) {
      showError("Enter the DRIFT Device ID shown in the app.");
      return;
    }
    const macMessage = identity.macError(deviceMacInput.value) || (identity.isRealMac(deviceMacInput.value) ? "" : "Enter the MAC shown by the device or app, in xx:xx:xx:xx:xx:xx format.");
    if (macMessage) {
      showError(macMessage);
      return;
    }
    rememberMac(identity.normalizeMac(deviceMacInput.value));
    showDeviceSummary(deviceId);
    button.disabled = true;
    button.textContent = "Checking device…";
    try {
      await startByDeviceId(deviceId);
    } catch (reason) {
      showError(reason instanceof Error ? reason.message : "Device could not be found.");
    } finally {
      button.disabled = false;
      button.textContent = "Next";
    }
  });
  document.querySelectorAll("[data-product]").forEach(button => {
    button.addEventListener("click", () => beginCheckout(button.dataset.product, button));
  });

  if (new URLSearchParams(location.search).has("session_id")) {
    deviceEntry.hidden = true;
    plans.hidden = true;
    success.hidden = false;
    if (pairingToken) {
      void pollActivation();
      pollHandle = setInterval(pollActivation, 4000);
    } else {
      showError("This payment return is missing its activation token. Refresh the licence in the DRIFT app.");
    }
  } else if (pairingToken) {
    deviceEntry.hidden = true;
    void loadPairing().catch(reason => {
      showError(reason instanceof Error ? reason.message : "This activation link is invalid or expired.");
      deviceEntry.hidden = false;
      deviceSummary.hidden = true;
      plans.hidden = true;
    });
  }

  const presetMac = identity.normalizeMac(new URLSearchParams(location.search).get("mac") || "");
  if (identity.isRealMac(presetMac)) {
    rememberMac(presetMac);
  } else {
    const storedMac = rememberedMac();
    if (storedMac) deviceMacInput.value = storedMac;
  }
})();
