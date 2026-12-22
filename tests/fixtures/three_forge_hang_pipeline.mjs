// Infinite-loop custom pipeline fixture for timeout and process-tree termination tests.
import fs from "node:fs";
import { spawn } from "node:child_process";

const pidFile = process.env.THREE_FORGE_TEST_PID_FILE;
if (pidFile) fs.writeFileSync(pidFile, String(process.pid), "utf8");
const child = spawn(process.execPath, ["-e", "setInterval(() => {}, 1000);"], {
  stdio: "ignore",
  windowsHide: true,
});
if (pidFile) fs.writeFileSync(`${pidFile}.child`, String(child.pid), "utf8");
setInterval(() => {}, 1000);
