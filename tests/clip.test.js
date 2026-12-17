// CLIP: tests for ClipboardToTerminal (js/untrustide/clipboard-to-terminal).
// Source: vscode.env.clipboard.readText(). Sink: argument 0 of sendText on a terminal obtained from
// window.createTerminal(), window.activeTerminal or a member of window.terminals.
// ours=FIRE means the query should report a path; ours=SILENT means it should not.
// ours=PROBE marks cases whose outcome depends on API-graph reach; record what happens.
// GAP cases run clipboard contents as a command by a route other than Terminal.sendText.
const vscode = require('vscode');
const cp = require('child_process');
const shellQuote = require('shell-quote');

// CASE CLIP-01 ours=FIRE existing=SILENT: clipboard text sent to a terminal returned by createTerminal
async function t1() {
  const text = await vscode.env.clipboard.readText();
  const term = vscode.window.createTerminal('run');
  term.show();
  term.sendText(text);
}

// CASE CLIP-02 ours=FIRE existing=SILENT: clipboard text sent to window.activeTerminal
async function t2() {
  const text = await vscode.env.clipboard.readText();
  vscode.window.activeTerminal.sendText(text);
}

// CASE CLIP-03 ours=FIRE existing=SILENT: clipboard text sent to an indexed member of window.terminals
async function t3() {
  const text = await vscode.env.clipboard.readText();
  vscode.window.terminals[0].sendText(text);
}

// CASE CLIP-04 ours=FIRE existing=SILENT: optional-chained activeTerminal with addNewLine=true
async function t4() {
  const text = await vscode.env.clipboard.readText();
  vscode.window.activeTerminal?.sendText(text, true);
}

// CASE CLIP-05 ours=FIRE existing=SILENT: createTerminal with an options object, sendText chained on the call
async function t5() {
  const text = await vscode.env.clipboard.readText();
  vscode.window.createTerminal({ name: 'run', cwd: '/tmp' }).sendText(text);
}

// CASE CLIP-06 ours=FIRE existing=SILENT: clipboard text embedded in a template-literal command
async function t6() {
  const text = await vscode.env.clipboard.readText();
  vscode.window.createTerminal('git').sendText(`git checkout ${text}`);
}

// CASE CLIP-07 ours=FIRE existing=SILENT: clipboard text concatenated into a command
async function t7() {
  const text = await vscode.env.clipboard.readText();
  vscode.window.activeTerminal.sendText('npm install ' + text.trim());
}

// CASE CLIP-08 ours=SILENT existing=SILENT: clipboard text quoted with shell-quote (no sanitizer is modelled, so it should be silent)
async function t8() {
  const text = await vscode.env.clipboard.readText();
  vscode.window.activeTerminal.sendText('echo ' + shellQuote.quote([text]));
}

// CASE CLIP-09 ours=FIRE existing=SILENT: clipboard text split into lines, each line sent
async function t9() {
  const text = await vscode.env.clipboard.readText();
  const term = vscode.window.createTerminal('batch');
  for (const line of text.split('\n')) {
    term.sendText(line);
  }
}

// CASE CLIP-10 ours=FIRE existing=SILENT: promise consumed with .then
function t10() {
  vscode.env.clipboard.readText().then(text => vscode.window.activeTerminal.sendText(text));
}

// CASE CLIP-11 ours=FIRE existing=SILENT: window and env destructured from require('vscode')
async function t11() {
  const { window, env } = require('vscode');
  const text = await env.clipboard.readText();
  window.createTerminal('run').sendText(text);
}

// CASE CLIP-12 ours=FIRE existing=SILENT: command registered as a VS Code command (typical extension shape)
function activate(context) {
  context.subscriptions.push(
    vscode.commands.registerCommand('ext.runClipboard', async () => {
      const text = await vscode.env.clipboard.readText();
      vscode.window.activeTerminal.sendText(text);
    })
  );
}

// CASE CLIP-13 ours=FIRE existing=SILENT: terminal passed into a helper that calls sendText
function runIn(term, cmd) {
  term.sendText(cmd);
}
async function t13() {
  const text = await vscode.env.clipboard.readText();
  runIn(vscode.window.createTerminal('helper'), text);
}

// CASE CLIP-14 ours=PROBE existing=SILENT: terminal stored on this and used from another method
class Runner {
  constructor() {
    this.term = vscode.window.createTerminal('runner');
  }
  async run() {
    const text = await vscode.env.clipboard.readText();
    this.term.sendText(text);
  }
}

// CASE CLIP-15 ours=PROBE existing=SILENT: window.terminals iterated with for-of (getAMember may not cover iteration)
async function t15() {
  const text = await vscode.env.clipboard.readText();
  for (const term of vscode.window.terminals) {
    term.sendText(text);
  }
}

// CASE CLIP-16 ours=PROBE existing=SILENT: window.terminals iterated with forEach
async function t16() {
  const text = await vscode.env.clipboard.readText();
  vscode.window.terminals.forEach(term => term.sendText(text));
}

// CASE CLIP-17 ours=PROBE existing=SILENT: terminal obtained from the onDidOpenTerminal event (not in the sink model)
function t17() {
  vscode.window.onDidOpenTerminal(async term => {
    const text = await vscode.env.clipboard.readText();
    term.sendText(text);
  });
}

// CASE CLIP-18 ours=SILENT GAP existing=SILENT: clipboard text as shellArgs of createTerminal
async function t18() {
  const text = await vscode.env.clipboard.readText();
  vscode.window.createTerminal({ name: 'run', shellPath: '/bin/sh', shellArgs: ['-c', text] });
}

// CASE CLIP-19 ours=SILENT GAP existing=SILENT: clipboard text run as a task via ShellExecution
async function t19() {
  const text = await vscode.env.clipboard.readText();
  const task = new vscode.Task(
    { type: 'shell' },
    vscode.TaskScope.Workspace,
    'clip',
    'ext',
    new vscode.ShellExecution(text)
  );
  return vscode.tasks.executeTask(task);
}

// CASE CLIP-20 ours=SILENT GAP existing=SILENT: clipboard text run with child_process.exec
async function t20() {
  const text = await vscode.env.clipboard.readText();
  cp.exec(text);
}

// CASE CLIP-21 ours=SILENT existing=SILENT: clipboard is read but a constant command is sent
async function t21() {
  const text = await vscode.env.clipboard.readText();
  console.log(text.length);
  vscode.window.activeTerminal.sendText('git status');
}

// CASE CLIP-22 ours=SILENT existing=SILENT: clipboard only chooses between constant commands (control dependence)
async function t22() {
  const text = await vscode.env.clipboard.readText();
  vscode.window.activeTerminal.sendText(text.startsWith('http') ? 'open-url' : 'noop');
}

// CASE CLIP-23 ours=SILENT existing=SILENT: clipboard text used as the terminal name, not the command
async function t23() {
  const text = await vscode.env.clipboard.readText();
  const term = vscode.window.createTerminal(text);
  term.sendText('ls');
}

// CASE CLIP-24 ours=SILENT existing=SILENT: sendText on an object that is not a VS Code terminal
async function t24() {
  const text = await vscode.env.clipboard.readText();
  const fake = { sendText(s) { console.log(s); } };
  fake.sendText(text);
}

// CASE CLIP-25 ours=SILENT existing=SILENT: value written to the clipboard is not a source
async function t25(value) {
  await vscode.env.clipboard.writeText(value);
  vscode.window.activeTerminal.sendText(value);
}