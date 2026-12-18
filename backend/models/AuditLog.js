const mongoose = require("mongoose");

const AuditLogSchema = new mongoose.Schema({
  adminId: { type: mongoose.Schema.Types.ObjectId, ref: "Admin", required: true },
  bundleId: { type: String, required: true },
  action: { type: String, enum: ["game-link-updated", "orbit-portal-updated"], required: true },
  orbitMode: { type: String, enum: ["standard", "portal"], default: "standard" },
  portalURL: { type: String, default: "" },
  gameTitle: { type: String, default: "" },
  appStoreURL: { type: String, default: "" }
}, { timestamps: true });

module.exports = mongoose.model("AuditLog", AuditLogSchema);
