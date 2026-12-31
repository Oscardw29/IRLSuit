import { mkdirSync, writeFileSync, appendFileSync } from 'node:fs';
import { ObsClient } from '../../web/common/obs.js';

export const PASSWORD = 'prueba123';
export const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

export async function connectObs() {
  const obs = new ObsClient({ url: 'ws://127.0.0.1:4455', password: PASSWORD });
  await Promise.race([
    obs.connect(),
    sleep(180_000).then(() => { throw new Error('OBS WebSocket no respondió en 3 min'); }),
  ]);
  const { obsVersion, obsWebSocketVersion } = await obs.request('GetVersion');
  report(`OBS ${obsVersion}, WebSocket ${obsWebSocketVersion}`);
  return obs;
}

export async function addBrowserSource(obs, sceneName, inputName, url) {
  await obs.request('CreateInput', {
    sceneName, inputName, inputKind: 'browser_source', inputSettings: { url, width: 640, height: 360 },
  });
}

/** Imagen de una fuente en PNG (con transparencia), como data URL. */
export async function screenshot(obs, sourceName, file) {
  const { imageData } = await obs.request('GetSourceScreenshot', { sourceName, imageFormat: 'png' });
  if (file) {
    mkdirSync('capturas', { recursive: true });
    writeFileSync(`capturas/${file}.png`, Buffer.from(imageData.split(',')[1], 'base64'));
  }
  return imageData;
}

export function report(line) {
  console.log(line);
  console.log(`::notice::${line}`);
  if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, `- ${line}\n`);
}
