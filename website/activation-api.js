(function (root) {
  async function callFunction(rootUrl, anonKey, name, payload, timeoutMs = 15000, fetcher = fetch) {
    if (
      !rootUrl ||
      !anonKey ||
      rootUrl.includes("YOUR_PROJECT_REF") ||
      anonKey === "YOUR_SUPABASE_ANON_KEY"
    ) {
      throw new Error("DRIFT website activation is not configured yet.");
    }
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), timeoutMs);
    try {
      let response;
      try {
        response = await fetcher(rootUrl + "/functions/v1/" + name, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            apikey: anonKey,
            Authorization: "Bearer " + anonKey
          },
          body: JSON.stringify(payload),
          signal: controller.signal
        });
      } catch (reason) {
        if (controller.signal.aborted) {
          throw new Error("The DRIFT service timed out. Please try again.");
        }
        throw new Error("The DRIFT service could not be reached. Please try again.");
      }

      let data;
      try {
        data = await response.json();
      } catch {
        if (controller.signal.aborted) {
          throw new Error("The DRIFT service timed out. Please try again.");
        }
        throw new Error("The DRIFT service returned an invalid response. Please try again.");
      }
      if (!response.ok) {
        throw new Error(data.message || data.error || "Request failed. Please try again.");
      }
      return data;
    } finally {
      clearTimeout(timeout);
    }
  }

  const api = Object.freeze({ callFunction });
  root.DriftActivationApi = api;
  if (typeof module !== "undefined" && module.exports) {
    module.exports = api;
  }
})(typeof window !== "undefined" ? window : globalThis);
