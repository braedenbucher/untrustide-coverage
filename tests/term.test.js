// TERM (new gap, not in the kit): terminal.sendText() runs shell commands without child_process,
// so no existing command sink covers it.
// Merged from the terminal addon group's terminal-test.js plus two kit controls (b_fileread2.js, w_webserver2.js;
// kit IDs in kit=) that send the same data to cp.exec instead. Function code unchanged.
const vscode = require("vscode");
const fs = require("fs");
const https = require("https");
const express = require("express");
const cp = require('child_process');

// CASE TERM-01 ours=FIRE existing=SILENT: file contents sent to a terminal created with createTerminal
// workspace file is read and sent to the terminal
function fileRead() {
  const script = fs.readFileSync(".vscode/build.sh", "utf8");
  const term = vscode.window.createTerminal("build");
  term.sendText("bash -c " + script);
}

// CASE TERM-02 ours=FIRE existing=SILENT: workspace setting sent to the active terminal
// workspace settings is controlled by the extension
function setting() {
  const cfg = vscode.workspace.getConfiguration("myext");
  const compiler = cfg.get("compilerPath");
  vscode.window.activeTerminal.sendText(compiler + " main.c");
}

// CASE TERM-03 ours=FIRE existing=SILENT: network response sent to a terminal stored in a class field (this.term)
// network response to the terminal
class Runner {
  constructor() {
    this.term = vscode.window.createTerminal("runner");
  }
  run(cmd) {
    this.term.sendText(cmd);
  }
}

function network() {
  const runner = new Runner();
  https.get("https://example.com/", (res) => {
    res.on("data", (chunk) => runner.run(chunk.toString()));
  });
}

// CASE TERM-04 ours=FIRE existing=SILENT: Express query parameter sent to vscode.window.terminals[0]
// webserver  request to the terminal
function webServer() {
  const app = express();
  app.get("/run", (req, res) => {
    vscode.window.terminals[0].sendText(req.query.cmd);
    res.send("ok");
  });
}

// CASE TERM-05 ours=SILENT existing=SILENT: negative: constant command (npm install)
// constant command npm install
function constant() {
  vscode.window.createTerminal("x").sendText("npm install");
}

// CASE TERM-06 ours=SILENT existing=SILENT: negative: file is read but only a constant command is sent
// untrusted ls is fine if the contents aren't read
function unused() {
  const data = fs.readFileSync("notes.txt", "utf8");
  console.log(data.length);
  vscode.window.activeTerminal.sendText("ls");
}

// CASE TERM-07 ours=SILENT existing=SILENT: negative: sendText on an object that is not a VS Code terminal
// sendtext on non vscode terminal
function notTerminal() {
  const fake = {
    sendText(t) {} 
  };
  fake.sendText(fs.readFileSync("x.txt", "utf8"));
}

// CASE TERM-08 ours=SILENT existing=FIRE kit=B1a: control for TERM-01: file read reaching cp.exec (fileRead-to-shell.ql reports it)
function b1a(p) {
  const t = fs.readFileSync(p, 'utf8');
  cp.exec(t);
}

// CASE TERM-09 ours=SILENT existing=FIRE kit=W6: control for TERM-04: Express query parameter reaching cp.exec (webServer-to-shell.ql reports it)
const app = express();
app.get('/run', (req, res) => {
  cp.exec(req.query.cmd);
  res.end();
});
app.listen(8085);
