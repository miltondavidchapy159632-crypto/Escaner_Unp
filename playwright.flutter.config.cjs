const { defineConfig } = require('@playwright/test');

const baseURL = (process.env.E2E_FLUTTER_BASE_URL || 'http://127.0.0.1:8130').replace(/\/$/, '');
const port = new URL(baseURL).port || (new URL(baseURL).protocol === 'https:' ? '443' : '80');
if (['8000', '8010'].includes(port)) {
  throw new Error('Las E2E Flutter no pueden apuntar a los puertos 8000 (datos reales) u 8010 (demo persistente). Use el runner aislado en los puertos 8124/8130.');
}

const configuredChannel = process.env.E2E_CHANNEL;
const defaultChannel = process.platform === 'win32' ? 'msedge' : '';
// E2E_CHANNEL=bundled fuerza el Chromium instalado por `playwright install`.
const channel = configuredChannel === 'bundled' ? '' : configuredChannel || defaultChannel;

module.exports = defineConfig({
  testDir: './tests/e2e-flutter',
  timeout: 180000,
  expect: { timeout: 15000 },
  fullyParallel: false,
  workers: 1,
  retries: process.env.CI ? 1 : 0,
  reporter: process.env.CI ? [['github'], ['list']] : 'list',
  outputDir: 'test-results/flutter',
  use: {
    baseURL,
    channel: channel || undefined,
    headless: process.env.E2E_HEADED !== '1',
    viewport: { width: 1366, height: 900 },
    actionTimeout: 15000,
    trace: process.env.CI ? 'retain-on-failure' : 'off',
    screenshot: 'only-on-failure',
    video: process.env.CI ? 'retain-on-failure' : 'off',
  },
});
