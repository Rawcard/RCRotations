// Electron smoke run: xvfb-run npx electron test/smoke-main.js
// Uses a fake WoW folder, opens the app, saves a rotation through the UI and
// checks that the companion addon file was written.
"use strict";
const { app, BrowserWindow } = require("electron");
const fs = require("fs");
const os = require("os");
const path = require("path");

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "rcw-"));
const root = path.join(tmp, "World of Warcraft");
fs.mkdirSync(path.join(root, "_classic_", "Interface", "AddOns", "RCRotations"), { recursive: true });
app.setPath("userData", path.join(tmp, "userData"));
fs.mkdirSync(app.getPath("userData"), { recursive: true });
fs.writeFileSync(path.join(app.getPath("userData"), "settings.json"), JSON.stringify({ wowRoot: root }));

require("../main.js");

app.on("browser-window-created", (_e, win) => {
  win.webContents.on("did-finish-load", async () => {
    const wait = (ms) => new Promise((r) => setTimeout(r, ms));
    let out = { ok: false };
    try {
      for (let i = 0; i < 40; i++) {
        if (await win.webContents.executeJavaScript("document.querySelectorAll('.line').length > 0")) break;
        await wait(250);
      }
      out.lines = await win.webContents.executeJavaScript("document.querySelectorAll('.line').length");
      // opens on WoW Forever, grouped the way the addon groups them
      out.game = await win.webContents.executeJavaScript("document.querySelector('#gameSeg [aria-pressed=true]').dataset.game");
      out.groups = await win.webContents.executeJavaScript("[...document.querySelectorAll('#rotList .spec h3')].map((h) => h.textContent).join('|')");
      out.opened = await win.webContents.executeJavaScript("document.querySelector('#main h2').textContent");
      if (process.env.SHOT) { await wait(500); const img = await win.webContents.capturePage(); fs.writeFileSync(process.env.SHOT, img.toPNG()); }
      out.status = await win.webContents.executeJavaScript("document.getElementById('dataStatus').textContent");
      await win.webContents.executeJavaScript("document.getElementById('saveBtn').click(); document.getElementById('saveName').value = 'Smoke Test'; document.getElementById('saveGo').click();");
      await wait(1000);
      const file = path.join(root, "_classic_", "Interface", "AddOns", "RCRotations_MyRotations", "MyRotations.lua");
      out.written = fs.existsSync(file) && fs.readFileSync(file, "utf8").includes('name = "Smoke Test"');
      out.saved = await win.webContents.executeJavaScript("document.getElementById('savedList').textContent");
      out.next = await win.webContents.executeJavaScript("!document.getElementById('nextStep').hidden && document.getElementById('nextStep').textContent.includes('Smoke Test (Workshop)')");
      if (process.env.SHOT2) { await wait(300); const img = await win.webContents.capturePage(); fs.writeFileSync(process.env.SHOT2, img.toPNG()); }
      // switch to MoP Classic: spec groups, no Forever rotations
      out.mop = await win.webContents.executeJavaScript("document.querySelector('[data-game=mop]').click(); [...document.querySelectorAll('#rotList .spec h3')].map((h) => h.textContent).join('|')");
      out.build = await win.webContents.executeJavaScript("document.getElementById('tabBuild').click(); new Promise((r) => setTimeout(() => r(document.getElementById('builder').textContent.length), 300))");
      if (process.env.SHOT3) { const img = await win.webContents.capturePage(); fs.writeFileSync(process.env.SHOT3, img.toPNG()); }
      out.ok = out.build > 0 && out.lines > 0 && out.written && out.game === "forever" && /Starter/.test(out.groups) && /Levelling/.test(out.groups)
        && /End game/.test(out.groups) && out.next && !/Levelling/.test(out.mop) && out.mop.length > 0;
    } catch (err) { out.error = String(err); }
    console.log("SMOKE " + JSON.stringify(out));
    fs.rmSync(tmp, { recursive: true, force: true });
    app.exit(out.ok ? 0 : 1);
  });
});
