(() => {
  const page = document.body.dataset.page;
  document.querySelectorAll("[data-nav]").forEach((link) => {
    if (link.dataset.nav === page) link.classList.add("active");
  });

  if (page !== "home") return;
  const panel = document.getElementById("activation-panel");
  const home = document.getElementById("home-main");
  if (!panel) return;
  const params = new URLSearchParams(location.search);
  const path = location.pathname.replace(/\/+$/, "");
  const wantsActivation =
    location.hash === "#activation-panel" ||
    params.has("token") ||
    params.has("session_id") ||
    path.endsWith("/activate") ||
    path.endsWith("/success");
  if (wantsActivation) {
    panel.hidden = false;
    if (home) home.hidden = true;
    document.body.dataset.page = "activation";
    document.querySelectorAll("[data-nav]").forEach((link) => {
      link.classList.toggle("active", link.dataset.nav === "activation");
    });
  }
})();
