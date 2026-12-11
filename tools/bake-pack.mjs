#!/usr/bin/env node
// Bake the curated pack of patch-gg/pixelfx shaders & compact .pfx binary assets.

import { execFileSync } from "node:child_process";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const THIS_DIR = dirname(fileURLToPath(import.meta.url));
const BAKER = join(THIS_DIR, "bake-shader.mjs");

const PACK = [
  ["fire/campfire",        ["--out-name", "campfire",           "--scale", "3", "--max-dim", "40", "--max-frames", "24", "--glow", "0.28"]],
  ["fire/spirit-flame",    ["--out-name", "spirit-flame",       "--scale", "3", "--max-dim", "42", "--max-frames", "24", "--glow", "0.26"]],
  ["fire/candle",          ["--out-name", "candle",             "--scale", "3", "--max-dim", "42", "--max-frames", "24", "--glow", "0.24"]],
  ["critters/ghost",       ["--out-name", "ghost",              "--scale", "3", "--max-dim", "42", "--max-frames", "20", "--glow", "0.16"]],
  ["critters/slime",       ["--out-name", "slime",              "--scale", "3", "--max-dim", "42", "--max-frames", "18", "--glow", "0.14"]],
  ["critters/wisp",        ["--out-name", "wisp",               "--scale", "3", "--max-dim", "42", "--max-frames", "22", "--glow", "0.24"]],
  ["arcane/portal",        ["--out-name", "portal",             "--scale", "3", "--max-dim", "44", "--max-frames", "20", "--glow", "0.26"]],
  ["lightning/plasma-ball",["--out-name", "plasma-ball",        "--scale", "3", "--max-dim", "42", "--max-frames", "24", "--glow", "0.25"]],
  ["lightning/tesla-coil", ["--out-name", "tesla-coil",         "--scale", "3", "--max-dim", "46", "--max-frames", "20", "--glow", "0.30"]],
  ["lightning/storm-cloud",["--out-name", "storm-cloud",        "--scale", "3", "--max-dim", "46", "--max-frames", "22", "--glow", "0.24"]],
  ["ice/ice-crystal",      ["--out-name", "ice-crystal",        "--scale", "3", "--max-dim", "42", "--max-frames", "24", "--glow", "0.22"]],
  ["scifi/energy-core",    ["--out-name", "energy-core",        "--scale", "3", "--max-dim", "42", "--max-frames", "20", "--glow", "0.25"]],
  ["pickups/gem-spin",     ["--out-name", "gem-spin",           "--scale", "4", "--max-dim", "36", "--max-frames", "20", "--glow", "0.20"]],
  ["shadow/black-hole",    ["--out-name", "black-hole",         "--scale", "3", "--max-dim", "46", "--max-frames", "24", "--glow", "0.22"]],
  ["impacts/hit-spark",    ["--out-name", "cursor-burst-spark", "--mode", "cursor", "--scale", "2", "--max-dim", "40", "--fps", "20", "--max-frames", "10", "--glow", "0.20"]],
  ["lightning/zap-hit",    ["--out-name", "cursor-burst-zap",   "--mode", "cursor", "--scale", "2", "--max-dim", "40", "--fps", "18", "--max-frames", "14", "--glow", "0.22"]],
];

console.log(`Baking ${PACK.length} pixel-art effects from patch-gg/pixelfx...`);
for (const [id, extra] of PACK) {
  execFileSync(process.execPath, [BAKER, id, ...extra], { stdio: "inherit" });
}
console.log("Done!");
