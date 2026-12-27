// Render an authored HTML draft from any project without changing the skill.
const fs = require('node:fs');
const path = require('node:path');
const { pathToFileURL } = require('node:url');

const [draft, stem, mode] = process.argv.slice(2);
if (!draft || !stem || (mode && mode !== '--pdf')) {
  throw new Error('Usage: node render.cjs draft.html output/guide [--pdf]');
}
const output = path.resolve(stem + '.html');
if (path.resolve(draft) === output) throw new Error('Choose a separate output stem to preserve the draft.');

function asset(name, encoding = 'utf8') {
  return fs.readFileSync(path.join(__dirname, '..', 'assets', name), encoding);
}

function font(name, family, weight) {
  const bytes = asset(name + '-latin-' + weight + '-normal.woff2', 'base64');
  return "@font-face{font-family:'" + family + "';font-weight:" + weight +
    ";src:url(data:font/woff2;base64," + bytes + ") format('woff2')}";
}

const styles = [
  '/* ' + asset('nunito-LICENSE.txt') + ' */',
  '/* ' + asset('titan-one-LICENSE.txt') + ' */',
  font('nunito', 'Nunito', 700),
  font('nunito', 'Nunito', 900),
  font('titan-one', 'Titan One', 400),
  asset('guide.css')
].join('\n');
const source = fs.readFileSync(draft, 'utf8');
const marker = '/* pocket-guide */';
if (!source.includes(marker)) throw new Error('Keep the style marker from assets/example.html.');
fs.mkdirSync(path.dirname(output), { recursive: true });
fs.writeFileSync(output, source.replace(marker, () => styles));
console.log(output);

async function printGuide() {
  const { chromium } = require(require.resolve('playwright', { paths: [process.cwd()] }));
  const browser = await chromium.launch({ executablePath: process.env.CHROMIUM_PATH || undefined });
  try {
    const page = await browser.newPage({ viewport: { width: 360, height: 800 } });
    await page.goto(pathToFileURL(output).href);
    await page.evaluate(() => document.fonts.ready);
    if (await page.evaluate(() => document.documentElement.scrollWidth > innerWidth)) {
      throw new Error('Content is wider than the phone screen.');
    }
    if (await page.evaluate(() => Array.from(document.images).some(image => !image.naturalWidth))) {
      throw new Error('An image did not load.');
    }
    await page.screenshot({ path: stem + '-phone.png', fullPage: true });
    await page.setViewportSize({ width: 600, height: 860 });
    await page.emulateMedia({ media: 'print' });
    const pages = await page.locator('article').all();
    if (!pages.length) throw new Error('Wrap each page in an article.');
    for (const [index, article] of pages.entries()) {
      const tooBig = await article.evaluate(element =>
        element.scrollHeight > element.clientHeight || element.scrollWidth > element.clientWidth);
      if (tooBig) throw new Error('Shorten or split page ' + (index + 1) + ' before printing.');
      await article.screenshot({ path: stem + '-' + (index + 1) + '.png' });
    }
    await page.pdf({ path: stem + '.pdf', printBackground: true, preferCSSPageSize: true, tagged: true });
    console.log(stem + '.pdf');
  } finally {
    await browser.close();
  }
}
if (mode === '--pdf') printGuide().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
