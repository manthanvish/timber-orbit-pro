require("dotenv").config();

const path = require("path");
const express = require("express");
const helmet = require("helmet");
const rateLimit = require("express-rate-limit");
const mongoose = require("mongoose");
const { router: routes, handlePortalRoute } = require("./routes");

const required = ["MONGO_URI", "JWT_SECRET", "APP_BUNDLE_ID"];
const missing = required.filter(key => !process.env[key]);
if (missing.length) {
  console.error(`Missing required environment variables: ${missing.join(", ")}`);
  process.exit(1);
}
if (Buffer.byteLength(process.env.JWT_SECRET, "utf8") < 32) {
  console.error("JWT_SECRET must contain at least 32 bytes");
  process.exit(1);
}

const app = express();
app.disable("x-powered-by");
app.set("trust proxy", process.env.TRUST_PROXY === "1" ? 1 : false);
app.use(helmet({ contentSecurityPolicy: { directives: {
  defaultSrc: ["'self'"], scriptSrc: ["'self'"], styleSrc: ["'self'"], imgSrc: ["'self'", "data:"],
  connectSrc: ["'self'"], objectSrc: ["'none'"], frameAncestors: ["'none'"], baseUri: ["'self'"]
} } }));
app.use(express.json({ limit: "10kb", strict: true }));
const apiLimiter = rateLimit({ windowMs: 15 * 60 * 1000, limit: 100, standardHeaders: "draft-8", legacyHeaders: false });
app.use("/api", apiLimiter);
app.use("/api/auth", rateLimit({ windowMs: 15 * 60 * 1000, limit: 8, standardHeaders: "draft-8", legacyHeaders: false }));
app.use("/api", routes);
app.get("/orbit-portal", apiLimiter, handlePortalRoute);
app.use("/admin", express.static(path.join(__dirname, "..", "backend-demo"), { index: "index.html", maxAge: "5m" }));
app.get("/", (_req, res) => res.redirect(302, "/admin/"));
app.use((error, _req, res, _next) => {
  if (error instanceof SyntaxError && "body" in error) return res.status(400).json({ message: "Invalid JSON body" });
  res.status(500).json({ message: "Request could not be completed" });
});

mongoose.connect(process.env.MONGO_URI).then(() => {
  const port = Number(process.env.PORT) || 3000;
  app.listen(port, "0.0.0.0", () => console.log(`Timber Orbit API listening on ${port}`));
}).catch(() => {
  console.error("Could not connect to MongoDB. Check MONGO_URI and Atlas network access.");
  process.exit(1);
});
