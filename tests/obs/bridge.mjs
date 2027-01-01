// Prueba 3: ¿puede la página puente, abierta dentro de OBS, controlar ese mismo OBS?
import { ObsClient } from '../../web/common/obs.js';
import { addBrowserSource, connectObs, PASSWORD, report, screenshot, sleep } from './lib.mjs';

const hash = `#auto=B&p=${PASSWORD}`;
const variants = [
  ['control (localhost)', `http://localhost:8099/puente/index.html${hash}`],
  ['archivo local', `http://absolute/${process.cwd().replaceAll('\\', '/').replace(/^\//, '')}/web/puente/index.html${hash}`],
  ['página publicada', `https://oscardw29.github.io/IRLSuit/puente/${hash}`],
];

const obs = await connectObs();

const stranger = new ObsClient({ url: 'ws://127.0.0.1:4455', password: 'equivocada' });
const rejected = await Promise.race([
  stranger.connect().then(() => false, (error) => error.message === 'Contraseña incorrecta'),
  sleep(10_000).then(() => false),
]);
report(`Contraseña equivocada: ${rejected ? 'avisa' : 'NO avisa'}`);
await obs.request('CreateScene', { sceneName: 'A' });
await obs.request('CreateScene', { sceneName: 'B' });

const results = {};
for (const [index, [name, url]] of variants.entries()) {
  await obs.request('SetCurrentProgramScene', { sceneName: 'A' });
  await addBrowserSource(obs, 'A', `puente-${index}`, url);
  results[name] = false;
  for (let i = 0; i < 40 && !results[name]; i++) {
    await sleep(1000);
    const { currentProgramSceneName } = await obs.request('GetCurrentProgramScene');
    results[name] = currentProgramSceneName === 'B';
  }
  await screenshot(obs, `puente-${index}`, `puente-${index}`);
  await obs.request('RemoveInput', { inputName: `puente-${index}` });
  report(`Puente como ${name}: ${results[name] ? 'controla OBS' : 'NO controla OBS'}`);
}
process.exit(rejected && results['página publicada'] ? 0 : 1);
