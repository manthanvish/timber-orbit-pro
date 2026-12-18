const express = require("express");
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");
const Admin = require("./models/Admin");
const AppConfig = require("./models/AppConfig");
const AuditLog = require("./models/AuditLog");
const requireAdmin = require("./middleware/auth");

const router = express.Router();

function isApprovedHttpsURL(value) {
  try {
    const url = new URL(value);
    if (url.username || url.password || !url.hostname) return false;
    const host = url.hostname.toLowerCase();
    if (host === "file" || value.toLowerCase().includes("file:///")) return false;
    if (url.protocol === "https:") return host.includes(".") || host === "localhost";
    return url.protocol === "http:" && (host === "localhost" || host === "127.0.0.1");
  } catch {
    return false;
  }
}

function isApprovedAppStoreURL(value) {
  if (!isApprovedHttpsURL(value)) return false;
  try {
    const url = new URL(value);
    return url.protocol === "https:" &&
      url.hostname.toLowerCase() === "apps.apple.com" &&
      /^\/(?:[a-z]{2}\/)?app\/.+/.test(url.pathname.toLowerCase());
  } catch {
    return false;
  }
}

async function handlePortalRoute(_req, res) {
  try {
    const bundleId = process.env.APP_BUNDLE_ID;
    const config = await AppConfig.findOne({ bundleId }).select("orbitMode portalURL").lean();
    if (config && config.orbitMode === "portal" && isApprovedHttpsURL(config.portalURL)) {
      return res.set("Cache-Control", "no-store").redirect(302, config.portalURL);
    }
    return res.status(404).set("Cache-Control", "no-store").json({
      orbitMode: config?.orbitMode || "standard",
      active: false,
      message: "No active Orbit Portal configured"
    });
  } catch {
    return res.status(503).json({ message: "Orbit Portal service is temporarily unavailable" });
  }
}

router.get("/health", (_req, res) => res.json({ status: "ok" }));

router.post("/auth/login", async (req, res) => {
  const email = typeof req.body.email === "string" ? req.body.email.toLowerCase().trim() : "";
  const password = typeof req.body.password === "string" ? req.body.password : "";
  if (!email || !password || email.length > 254 || password.length > 256) {
    return res.status(400).json({ message: "Email and password are required" });
  }

  try {
    const admin = await Admin.findOne({ email }).select("+passwordHash");
    const valid = admin && await bcrypt.compare(password, admin.passwordHash);
    if (!valid) return res.status(401).json({ message: "Invalid email or password" });

    const token = jwt.sign({ role: "admin" }, process.env.JWT_SECRET, {
      algorithm: "HS256", subject: String(admin._id), expiresIn: "15m", issuer: "timber-orbit-backend"
    });
    res.set("Cache-Control", "no-store").json({ token, expiresIn: 900, email: admin.email });
  } catch {
    res.status(503).json({ message: "Sign-in is temporarily unavailable" });
  }
});

router.get("/orbit-portal", handlePortalRoute);

router.get("/config", async (req, res) => {
  const bundleId = typeof req.query.bundleId === "string" ? req.query.bundleId.trim() : "";
  if (!bundleId || bundleId !== process.env.APP_BUNDLE_ID) {
    return res.status(404).json({ message: "App configuration not found" });
  }
  try {
    const config = await AppConfig.findOne({ bundleId })
      .select("bundleId orbitMode portalURL gameTitle appStoreURL adJson")
      .lean();
    const orbitMode = config?.orbitMode === "portal" ? "portal" : "standard";
    const activePortalURL = orbitMode === "portal" && isApprovedHttpsURL(config?.portalURL)
      ? config.portalURL
      : null;
    const hasRelatedGame = Boolean(config?.gameTitle && isApprovedAppStoreURL(config?.appStoreURL));

    res.set("Cache-Control", "no-store").json({
      bundleId,
      orbitMode,
      portalPath: "/orbit-portal",
      portalURL: activePortalURL,
      ad_json: orbitMode === "portal" && config?.adJson && typeof config.adJson === "object" ? config.adJson : null,
      relatedGame: hasRelatedGame ? { title: config.gameTitle, appStoreURL: config.appStoreURL } : null
    });
  } catch {
    res.status(503).json({ message: "Configuration is temporarily unavailable" });
  }
});

router.get("/admin/config", requireAdmin, async (_req, res) => {
  try {
    const bundleId = process.env.APP_BUNDLE_ID;
    const config = await AppConfig.findOne({ bundleId }).lean();
    const audit = await AuditLog.find({ bundleId }).sort({ createdAt: -1 }).limit(10)
      .select("action orbitMode portalURL gameTitle appStoreURL createdAt").lean();
    res.set("Cache-Control", "no-store").json({ bundleId, config: config ? {
      orbitMode: config.orbitMode || "standard",
      portalURL: config.portalURL || "",
      title: config.gameTitle || "",
      appStoreURL: config.appStoreURL || "",
      adJson: config.adJson || null,
      updatedAt: config.updatedAt
    } : null, audit });
  } catch {
    res.status(503).json({ message: "Admin configuration is temporarily unavailable" });
  }
});

router.put("/admin/config", requireAdmin, async (req, res) => {
  const rawMode = typeof req.body.orbitMode === "string" ? req.body.orbitMode.trim().toLowerCase() : "standard";
  if (rawMode !== "standard" && rawMode !== "portal") {
    return res.status(400).json({ message: "orbitMode must be 'standard' or 'portal'" });
  }

  const portalURL = typeof req.body.portalURL === "string" ? req.body.portalURL.trim() : "";
  if (rawMode === "portal" && !isApprovedHttpsURL(portalURL)) {
    return res.status(400).json({ message: "Enter a valid HTTPS destination URL for portal mode" });
  }
  if (portalURL && !isApprovedHttpsURL(portalURL)) {
    return res.status(400).json({ message: "Portal URL must be a valid HTTPS link" });
  }

  const title = typeof req.body.title === "string" ? req.body.title.trim() : "";
  const appStoreURL = typeof req.body.appStoreURL === "string" ? req.body.appStoreURL.trim() : "";
  const hasAnyGameField = Boolean(title || appStoreURL);
  if (hasAnyGameField && (!title || title.length > 60 || !isApprovedAppStoreURL(appStoreURL))) {
    return res.status(400).json({ message: "Enter a game title and a valid HTTPS apps.apple.com/app/ link" });
  }

  const hasAdJson = Object.prototype.hasOwnProperty.call(req.body, "ad_json") ||
    Object.prototype.hasOwnProperty.call(req.body, "adJson");
  const rawAdJson = req.body.ad_json ?? req.body.adJson;
  let sanitizedAdJson;
  if (hasAdJson) {
    if (rawAdJson === null || rawAdJson === "") {
      sanitizedAdJson = null;
    } else if (typeof rawAdJson === "object" && !Array.isArray(rawAdJson)) {
      sanitizedAdJson = {};
      for (const [k, v] of Object.entries(rawAdJson)) {
        if (typeof k === "string" && k.length <= 64 && typeof v === "string" && v.length <= 256) {
          sanitizedAdJson[k] = v.trim();
        }
      }
    } else {
      return res.status(400).json({ message: "ad_json must be an object of string key/value pairs" });
    }
  }

  try {
    const bundleId = process.env.APP_BUNDLE_ID;
    const updateFields = { bundleId, orbitMode: rawMode, portalURL, gameTitle: title, appStoreURL };
    if (hasAdJson) {
      updateFields.adJson = sanitizedAdJson;
    }
    const config = await AppConfig.findOneAndUpdate(
      { bundleId },
      { $set: updateFields },
      { new: true, upsert: true, runValidators: true, setDefaultsOnInsert: true }
    ).lean();
    await AuditLog.create({
      adminId: req.adminId,
      bundleId,
      action: rawMode === "portal" || portalURL ? "orbit-portal-updated" : "game-link-updated",
      orbitMode: config.orbitMode,
      portalURL: config.portalURL,
      gameTitle: config.gameTitle,
      appStoreURL: config.appStoreURL
    });
    res.set("Cache-Control", "no-store").json({
      success: true,
      config: {
        orbitMode: config.orbitMode,
        portalURL: config.portalURL,
        title: config.gameTitle,
        appStoreURL: config.appStoreURL,
        adJson: config.adJson || null,
        updatedAt: config.updatedAt
      }
    });
  } catch {
    res.status(503).json({ message: "Could not save configuration" });
  }
});

module.exports = { router, handlePortalRoute };
