// Run: node build.mjs   Writes FXStudio.rbxmx from plugin.luau and the presets in ../index.html (needs Playwright).
import { readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
const { chromium } = createRequire(import.meta.url)('playwright');
const here = new URL('.', import.meta.url), source = readFileSync(new URL('plugin.luau', here), 'utf8');
if (source.includes(']]>')) throw new Error('plugin.luau must not contain ]]>');

const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const page = await browser.newPage();
await page.goto(new URL('../index.html', here).href);
await page.waitForFunction(() => window.FX);
const xml = await page.evaluate(() => FX.rbxmx(FX.project.effects)); // a fresh browser profile holds only the presets
await browser.close();

const at = xml.indexOf('<Item '), end = xml.lastIndexOf('</roblox>');
writeFileSync(new URL('FXStudio.rbxmx', here), `${xml.slice(0, at)}<Item class="Script" referent="FXSTUDIO"><Properties><string name="Name">FXStudio</string><ProtectedString name="Source"><![CDATA[${source}]]></ProtectedString></Properties>${xml.slice(at, end)}</Item>\n${xml.slice(end)}`);
