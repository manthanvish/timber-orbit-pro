const mongoose = require("mongoose");

const AppConfigSchema = new mongoose.Schema({
  bundleId: { type: String, required: true, unique: true, trim: true },
  orbitMode: { type: String, enum: ["standard", "portal"], default: "standard", required: true },
  portalURL: { type: String, trim: true, maxlength: 500, default: "" },
  gameTitle: { type: String, trim: true, maxlength: 60, default: "" },
  appStoreURL: { type: String, trim: true, maxlength: 500, default: "" },
  adJson: { type: mongoose.Schema.Types.Mixed, default: null }
}, { timestamps: true });

module.exports = mongoose.model("AppConfig", AppConfigSchema);
