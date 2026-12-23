const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');

const script = fs.readFileSync(
  path.join(__dirname, '../../lib/oxidized/web/public/scripts/theme-toggle.js'), 'utf8'
);

function page(savedTheme, dark, failStorage = false) {
  let storedTheme = savedTheme;
  let domReady;
  let click;
  let change;
  const attributes = {};
  const buttonAttributes = {};
  const icon = {};
  let buttonReady = false;
  const button = {
    querySelector: () => icon,
    setAttribute: (name, value) => { buttonAttributes[name] = value; },
    addEventListener: (event, listener) => { if (event === 'click') click = listener; }
  };
  const system = {
    matches: dark,
    addEventListener: (event, listener) => { if (event === 'change') change = listener; }
  };
  const document = {
    documentElement: { setAttribute: (name, value) => { attributes[name] = value; } },
    getElementById: () => buttonReady ? button : null,
    addEventListener: (event, listener) => { if (event === 'DOMContentLoaded') domReady = listener; }
  };
  const localStorage = {
    getItem: () => storedTheme,
    setItem: (key, value) => {
      if (failStorage) throw new Error('Storage unavailable');
      storedTheme = value;
    }
  };
  vm.runInNewContext(script, { document, localStorage, window: { matchMedia: () => system } });

  return {
    theme: () => attributes['data-bs-theme'],
    mode: () => storedTheme,
    icon: () => icon.className,
    label: () => buttonAttributes['aria-label'],
    ready: () => { buttonReady = true; domReady(); },
    click: () => click(),
    setSystem: (darkMode) => { system.matches = darkMode; change(); }
  };
}

test('auto is the default and follows system changes before and after the button loads', () => {
  for (const dark of [false, true]) {
    const app = page(null, dark);
    assert.equal(app.theme(), dark ? 'dark' : 'light');
    app.setSystem(!dark);
    assert.equal(app.theme(), dark ? 'light' : 'dark');
    app.ready();
    assert.equal(app.icon(), 'bi bi-circle-half');
    assert.equal(app.label(), 'Theme: auto (switch to light)');
    app.setSystem(dark);
    assert.equal(app.theme(), dark ? 'dark' : 'light');
  }
});

test('the button cycles through persistent manual modes and back to auto', () => {
  const app = page(null, true);
  app.ready();
  app.click();
  assert.equal(app.mode(), 'light');
  assert.equal(app.theme(), 'light');
  assert.equal(app.icon(), 'bi bi-sun-fill');
  app.setSystem(false);
  app.setSystem(true);
  assert.equal(app.theme(), 'light');
  app.click();
  assert.equal(app.mode(), 'dark');
  assert.equal(app.theme(), 'dark');
  assert.equal(app.icon(), 'bi bi-moon-fill');
  app.setSystem(false);
  assert.equal(app.theme(), 'dark');
  app.click();
  assert.equal(app.mode(), 'auto');
  assert.equal(app.theme(), 'light');
  assert.equal(app.icon(), 'bi bi-circle-half');
  app.setSystem(true);
  assert.equal(app.theme(), 'dark');
});

test('saved preferences survive reload and invalid preferences default to auto', () => {
  for (const mode of ['light', 'dark', 'auto', 'invalid']) {
    const app = page(mode, true);
    assert.equal(app.theme(), mode === 'light' ? 'light' : 'dark');
    app.ready();
    assert.equal(app.label(), 'Theme: ' + (mode === 'invalid' ? 'auto' : mode) +
      ' (switch to ' + (mode === 'light' ? 'dark' : mode === 'dark' ? 'auto' : 'light') + ')');
  }
});

test('a failed storage write still applies the selected theme', () => {
  const app = page(null, true, true);
  app.ready();
  assert.throws(() => app.click(), /Storage unavailable/);
  assert.equal(app.theme(), 'light');
  assert.equal(app.icon(), 'bi bi-sun-fill');
  assert.equal(app.label(), 'Theme: light (switch to dark)');
  assert.equal(app.mode(), null);
});
