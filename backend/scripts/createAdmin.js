require("dotenv").config();

const mongoose = require("mongoose");
const bcrypt = require("bcryptjs");
const Admin = require("../models/Admin");

async function main() {
  const email = (process.env.ADMIN_EMAIL || "").trim().toLowerCase();
  const password = process.env.ADMIN_PASSWORD || "";
  if (!process.env.MONGO_URI || !email || password.length < 16) {
    throw new Error("Set MONGO_URI, ADMIN_EMAIL, and a unique ADMIN_PASSWORD of at least 16 characters");
  }
  await mongoose.connect(process.env.MONGO_URI);
  try {
    const existing = await Admin.findOne({ email });
    if (existing) throw new Error("Admin already exists; public account registration is disabled");
    const passwordHash = await bcrypt.hash(password, 12);
    await Admin.create({ email, passwordHash, role: "admin" });
    console.log("Admin account created");
  } finally {
    await mongoose.disconnect();
  }
}

main().catch(error => {
  console.error(error.message);
  process.exit(1);
});
