(() => {
  const storageKey = "timber-orbit-related-game-demo-v2";
  const form = document.getElementById("config-form");
  const modeStandardInput = document.getElementById("mode-standard");
  const modePortalInput = document.getElementById("mode-portal");
  const portalInput = document.getElementById("portal-url");
  const portalError = document.getElementById("portal-error");
  const enabled = document.getElementById("enabled");
  const titleInput = document.getElementById("game-title");
  const urlInput = document.getElementById("game-url");
  const error = document.getElementById("url-error");
  const card = document.getElementById("promo-card");
  const previewTitle = document.getElementById("preview-title");
  const previewModeA = document.getElementById("preview-mode-a");
  const previewModePortal = document.getElementById("preview-mode-portal");
  const previewPortalURL = document.getElementById("preview-portal-url");
  const previewPortalLink = document.getElementById("preview-portal-link");
  const modeSummary = document.getElementById("mode-summary");
  const portalEndpoint = document.getElementById("portal-endpoint");
  const status = document.getElementById("status-summary");
  const saveState = document.getElementById("save-state");
  const authBar = document.getElementById("auth-bar");
  const loginForm = document.getElementById("login-form");
  const authStatus = document.getElementById("auth-status");
  const connectionLabel = document.getElementById("connection-label");
  const storageLabel = document.getElementById("storage-label");
  const footerHint = document.getElementById("footer-hint");

  const defaults = { orbitMode: "standard", portalURL: "", enabled: false, title: "", url: "" };
  const isHttpServed = window.location.protocol === "http:" || window.location.protocol === "https:";
  let adminToken = "";

  if (isHttpServed) {
    authBar.hidden = false;
    connectionLabel.textContent = "BACKEND READY";
    authStatus.textContent = "Sign in to load and save the settings the iOS app uses.";
  } else {
    // Opened as file://: nothing saved here can reach the backend or the app.
    document.getElementById("file-warning").hidden = false;
    connectionLabel.textContent = "NOT CONNECTED";
  }

  function readLocalConfig() {
    try {
      const raw = localStorage.getItem(storageKey);
      return raw ? { ...defaults, ...JSON.parse(raw) } : { ...defaults };
    } catch {
      return { ...defaults };
    }
  }

  // When served by the backend, the real settings come from the backend after sign-in,
  // so don't show stale browser-only values that the app never received.
  let config = isHttpServed ? { ...defaults } : readLocalConfig();

  function paint() {
    const isPortalMode = config.orbitMode === "portal";
    modeStandardInput.checked = !isPortalMode;
    modePortalInput.checked = isPortalMode;
    portalInput.value = config.portalURL || "";

    enabled.checked = Boolean(config.enabled);
    titleInput.value = config.title || "";
    urlInput.value = config.url || "";
    previewTitle.textContent = (config.title || "").trim() || "Your next game";

    const ready = Boolean(config.enabled && config.url);
    card.classList.toggle("hidden", !config.enabled);
    card.href = ready ? config.url : "#preview";
    card.setAttribute("aria-disabled", String(!ready));

    modeSummary.textContent = isPortalMode ? "Orbit Portal · Active" : "Standard · Game";
    const originPrefix = isHttpServed ? window.location.origin : "";
    portalEndpoint.textContent = isPortalMode && config.portalURL
      ? `${originPrefix}/orbit-portal → active`
      : `${originPrefix}/orbit-portal (inactive)`;
    status.textContent = isPortalMode
      ? (config.portalURL ? "Orbit Portal active" : "Add Portal URL")
      : (!config.enabled ? "Game mode (no card)" : ready ? "Link configured" : "Add a game URL");

    previewModeA.hidden = isPortalMode;
    previewModePortal.hidden = !isPortalMode;
    previewPortalURL.textContent = config.portalURL || "No Portal URL configured";
    previewPortalLink.href = isHttpServed ? "/orbit-portal" : (config.portalURL || "#preview");

    portalError.textContent = "";
    error.textContent = "";
  }

  function setUnsaved() {
    saveState.classList.add("pending");
    saveState.lastChild.textContent = " Unsaved changes";
  }

  [modeStandardInput, modePortalInput, enabled].forEach(el => el.addEventListener("change", setUnsaved));
  titleInput.addEventListener("input", setUnsaved);
  portalInput.addEventListener("input", () => {
    setUnsaved();
    portalError.textContent = "";
  });
  urlInput.addEventListener("input", () => {
    setUnsaved();
    error.textContent = "";
  });

  if (loginForm) {
    loginForm.addEventListener("submit", async event => {
      event.preventDefault();
      authStatus.classList.remove("err");
      authStatus.textContent = "Signing in...";
      const email = document.getElementById("admin-email").value.trim();
      const password = document.getElementById("admin-password").value;
      try {
        const res = await fetch("/api/auth/login", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ email, password })
        });
        const data = await res.json();
        if (!res.ok) throw new Error(data.message || "Sign-in failed");
        adminToken = data.token;
        authStatus.textContent = `Signed in as ${data.email}`;
        connectionLabel.textContent = "BACKEND CONNECTED";
        storageLabel.textContent = "MongoDB API";
        footerHint.innerHTML = '<span class="lock">⌑</span> Saved to backend MongoDB';

        const cfgRes = await fetch("/api/admin/config", {
          headers: { Authorization: `Bearer ${adminToken}` }
        });
        const cfgData = await cfgRes.json();
        if (cfgRes.ok && cfgData.config) {
          config = {
            orbitMode: cfgData.config.orbitMode || "standard",
            portalURL: cfgData.config.portalURL || "",
            enabled: Boolean(cfgData.config.appStoreURL),
            title: cfgData.config.title || "",
            url: cfgData.config.appStoreURL || ""
          };
          paint();
        }
      } catch (err) {
        authStatus.classList.add("err");
        authStatus.textContent = err.message;
      }
    });
  }

  function isApprovedPortalURL(raw) {
    try {
      if (raw.toLowerCase().includes("file:///")) return null;
      const parsed = new URL(raw);
      const host = parsed.hostname.toLowerCase();
      if (!host || parsed.username || parsed.password) return null;
      if (parsed.protocol === "https:" && (host.includes(".") || host === "localhost")) {
        return parsed.toString();
      }
      if (parsed.protocol === "http:" && (host === "localhost" || host === "127.0.0.1")) {
        return parsed.toString();
      }
      return null;
    } catch {
      return null;
    }
  }

  function isApprovedAppStoreURL(raw) {
    try {
      const parsed = new URL(raw);
      const okPath = /^\/(?:[a-z]{2}\/)?app\/.+/.test(parsed.pathname.toLowerCase());
      if (parsed.protocol === "https:" && parsed.hostname.toLowerCase() === "apps.apple.com" && okPath) {
        return parsed.toString();
      }
      return null;
    } catch {
      return null;
    }
  }

  form.addEventListener("submit", async event => {
    event.preventDefault();
    const orbitMode = modePortalInput.checked ? "portal" : "standard";
    const rawPortalURL = portalInput.value.trim();
    let portalURL = "";
    if (rawPortalURL) {
      const validated = isApprovedPortalURL(rawPortalURL);
      if (!validated) {
        portalError.textContent = "Enter a valid web URL (https://... or http://localhost:...). Local file:// paths are not allowed.";
        portalInput.focus();
        return;
      }
      portalURL = validated;
    }
    if (orbitMode === "portal" && !portalURL) {
      portalError.textContent = "Add a destination HTTPS URL before activating Orbit Portal mode.";
      portalInput.focus();
      return;
    }

    const title = titleInput.value.trim();
    const rawURL = urlInput.value.trim();
    let url = "";
    if (rawURL) {
      const validatedAppURL = isApprovedAppStoreURL(rawURL);
      if (!validatedAppURL) {
        error.textContent = "Enter a complete HTTPS apps.apple.com/app/ or apps.apple.com/<country>/app/ link.";
        urlInput.focus();
        return;
      }
      url = validatedAppURL;
    }
    if (enabled.checked && (!url || !title)) {
      error.textContent = "Add both a game title and App Store URL to show the More Games card.";
      (title ? urlInput : titleInput).focus();
      return;
    }

    if (adminToken) {
      try {
        const res = await fetch("/api/admin/config", {
          method: "PUT",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${adminToken}`
          },
          body: JSON.stringify({
            orbitMode,
            portalURL,
            title: enabled.checked ? title : "",
            appStoreURL: enabled.checked ? url : ""
          })
        });
        const data = await res.json();
        if (!res.ok) throw new Error(data.message || "Could not save to backend");
        config = {
          orbitMode: data.config.orbitMode,
          portalURL: data.config.portalURL,
          enabled: Boolean(data.config.appStoreURL),
          title: data.config.title,
          url: data.config.appStoreURL
        };
      } catch (err) {
        portalError.textContent = err.message;
        return;
      }
    } else {
      // Not signed in: refuse to "save" locally, because the iOS app would never see it.
      portalError.textContent = isHttpServed
        ? "Not saved: sign in above first. Only settings saved to the backend reach the iOS app."
        : "Not saved: open http://localhost:3000/admin/ (not the local file) and sign in first.";
      if (isHttpServed && authStatus) {
        authStatus.classList.add("err");
        authStatus.textContent = "Sign in required to save.";
        document.getElementById("admin-email").focus();
      }
      return;
    }

    paint();
    saveState.classList.remove("pending");
    saveState.lastChild.textContent = adminToken ? " Saved to backend" : " Saved in browser only";
  });

  document.getElementById("reset").addEventListener("click", () => {
    config = { ...defaults };
    localStorage.removeItem(storageKey);
    paint();
    saveState.classList.remove("pending");
    saveState.lastChild.textContent = " Demo reset";
  });

  card.addEventListener("click", event => {
    if (card.getAttribute("aria-disabled") === "true") event.preventDefault();
  });

  const dialog = document.getElementById("about-dialog");
  document.querySelector(".help").addEventListener("click", () => dialog.showModal());
  document.querySelector(".notice-close")?.addEventListener("click", event => event.currentTarget.closest(".notice").remove());
  document.querySelectorAll(".dialog-close,.dialog-done").forEach(button => button.addEventListener("click", () => dialog.close()));

  paint();
})();
