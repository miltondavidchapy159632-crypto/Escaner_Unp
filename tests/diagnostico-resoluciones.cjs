// Diagnóstico multi-resolución: detecta desbordes horizontales y el estado
// del sidebar en anchos típicos (otro equipo puede tener ventana/zoom distinto).
const { chromium } = require('@playwright/test');

const BASE = 'http://127.0.0.1:8000';
const ANCHOS = [1024, 1100, 1280, 1366, 1536, 1920];

async function revisar(ancho) {
  const browser = await chromium.launch({ headless: true });
  const context = await browser.newContext({ viewport: { width: ancho, height: 768 } });
  const page = await context.newPage();
  await page.goto(`${BASE}/`);
  await page.fill('#username', 'admin@ticontrol.local');
  await page.fill('#password', 'admin123');
  await page.click('#loginBtn');
  await page.waitForURL('**/panel.html');
  await page.waitForSelector('[data-seccion="dashboard"]');

  const datos = await page.evaluate(() => {
    const doc = document.documentElement;
    const fuera = [];
    document.querySelectorAll('main *').forEach((el) => {
      const r = el.getBoundingClientRect();
      if (r.width > 0 && r.right > window.innerWidth + 2) {
        if (fuera.length < 8) {
          fuera.push(`${el.tagName}.${String(el.className).slice(0, 46)} right=${Math.round(r.right)}`);
        }
      }
    });
    const buscar = document.querySelector('.topbar-search');
    const chip = document.querySelector('.user-chip');
    const sidebar = document.querySelector('.app-sidebar');
    const overflowBody = doc.scrollWidth - doc.clientWidth;
    const overflowMain = document.querySelector('.app-main').scrollWidth - document.querySelector('.app-main').clientWidth;
    return {
      anchoVentana: window.innerWidth,
      overflowBody,
      overflowMain,
      fuera,
      buscar: buscar ? Math.round(buscar.getBoundingClientRect().width) : null,
      chip: chip ? Math.round(chip.getBoundingClientRect().width) : null,
      sidebarVisible: sidebar ? getComputedStyle(sidebar).display !== 'none' : null,
    };
  });

  console.log(`\n=== ${ancho}px ===`);
  console.log(JSON.stringify(datos));
  await browser.close();
}

(async () => {
  for (const ancho of ANCHOS) {
    await revisar(ancho);
  }
})();
