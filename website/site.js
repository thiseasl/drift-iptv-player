(() => {
  const page = document.body.dataset.page;
  document.querySelectorAll("[data-nav]").forEach((link) => {
    if (link.dataset.nav === page) link.classList.add("active");
  });

  if (page !== "home" && page !== "activation") return;
  const panel = document.getElementById("activation-panel");
  const home = document.getElementById("home-main");
  if (!panel) return;

  function wantsActivation() {
    const params = new URLSearchParams(location.search);
    const path = location.pathname.replace(/\/+$/, "");
    return (
      location.hash === "#activation-panel" ||
      params.has("token") ||
      params.has("session_id") ||
      path.endsWith("/activate") ||
      path.endsWith("/success")
    );
  }

  function syncActivationPanel() {
    if (!home) return;
    const show = wantsActivation();
    panel.hidden = !show;
    home.hidden = show;
    document.body.dataset.page = show ? "activation" : "home";
    document.querySelectorAll("[data-nav]").forEach((link) => {
      link.classList.toggle("active", link.dataset.nav === document.body.dataset.page);
    });
  }

  if (document.body.dataset.page === "home" || home) {
    syncActivationPanel();
    window.addEventListener("hashchange", syncActivationPanel);
  }
})();
