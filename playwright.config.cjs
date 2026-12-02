const { defineConfig } = require('@playwright/test');

const baseURL = (process.env.E2E_BASE_URL || 'http://127.0.0.1:8123').replace(/\/$/, '');
const port = new URL(baseURL).port || (new URL(baseURL).protocol === 'https:' ? '443' : '80');
if (['8000', '8010'].includes(port)) {
  throw new Error('Las E2E no pueden apuntar a los puertos 8000 (datos reales) u 8010 (demo persistente). Use el runner aislado del puerto 8123.');
}
const configuredChannel = process.env.E2E_CHANNEL;
const defaultChannel = process.platform === 'win32' ? 'msedge' : '';
// E2E_CHANNEL=bundled fuerza el Chromium instalado por `playwright install`.
const channel = configuredChannel === 'bundled' ? '' : configuredChannel || defaultChannel;

module.exports = defineConfig({
  testDir: './tests/e2e',
  timeout: 120000,
  expect: { timeout: 10000 },
  fullyParallel: false,
  workers: 1,
  retries: process.env.CI ? 1 : 0,
  reporter: process.env.CI ? [['github'], ['list']] : 'list',
  use: {
    baseURL,
    channel: channel || undefined,
    headless: true,
    viewport: { width: 1366, height: 900 },
    actionTimeout: 10000,
    trace: process.env.CI ? 'retain-on-failure' : 'off',
    screenshot: 'only-on-failure',
    video: process.env.CI ? 'retain-on-failure' : 'off',
  },
  webServer: {
    command:
      process.env.E2E_SERVER_COMMAND ||
      `python ticontrol/manage.py runserver 127.0.0.1:${port} --noreload`,
    url: `${baseURL}/health/`,
    reuseExistingServer: !process.env.CI && process.env.E2E_ISOLATED !== 'true',
    timeout: 120000,
  },
});
