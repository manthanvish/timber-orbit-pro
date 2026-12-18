const jwt = require("jsonwebtoken");

module.exports = function requireAdmin(req, res, next) {
  const authorization = req.get("authorization") || "";
  if (!authorization.startsWith("Bearer ")) {
    return res.status(401).json({ message: "Admin sign-in required" });
  }
  try {
    const claims = jwt.verify(authorization.slice(7), process.env.JWT_SECRET, { algorithms: ["HS256"] });
    if (claims.role !== "admin" || typeof claims.sub !== "string") {
      return res.status(403).json({ message: "Admin access required" });
    }
    req.adminId = claims.sub;
    next();
  } catch {
    return res.status(401).json({ message: "Session expired. Sign in again." });
  }
};
