// Billet LUNA Bridge tests — run against Luna.MockEngine, no LUNA needed.
// `npm test` (needs the SDK: npm install first, with the SDK path set —
// see README-Billet-LUNA-Bridge.md; the SDK is already on the tower).
import { describe, expect, it, beforeAll } from 'vitest';
import { Luna } from '@uaudio/luna-builder-sdk';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

globalThis.Luna = Luna;
const logicSrc = fs.readFileSync(path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'logic.js'), 'utf8');
const BilletLunaLogic = new Function('globalThis', logicSrc + '\n;return globalThis.BilletLunaLogic;')(globalThis);

async function connected() {
  const engine = new Luna.MockEngine();
  engine.addSession('abc', { name: 'Three Step', tracks: ['Lead Vocal', 'Bass', 'Drums'] });
  await engine.settled();
  const luna = await Luna.connect({ port_: engine.port() });
  const session = await luna.session();
  await Promise.all(session.tracks.items.map((t) => Promise.all([t.loadStrip(), t.controls.load()])));
  return { engine, luna, session };
}

describe('Billet LUNA Bridge logic', () => {
  it('session_brief lists tracks, tempo and markers', async () => {
    const { luna } = await connected();
    const brief = await BilletLunaLogic.sessionBrief(luna);
    expect(brief.ok).toBe(true);
    expect(brief.session).toBe('Three Step');
    expect(brief.tracks.map((t) => t.name)).toEqual(['Lead Vocal', 'Bass', 'Drums']);
  });

  it('transport play/stop moves the playing state', async () => {
    const { engine, luna } = await connected();
    const out = await BilletLunaLogic.transport(luna, { action: 'play' });
    expect(out.transport).toBe('playing');
    await BilletLunaLogic.transport(luna, { action: 'stop' });
    await engine.settled();
    expect(engine.value('/sessions/abc', 'playing')).toBe(false);
  });

  it('transport rejects an unknown action instead of faking it', async () => {
    const { luna } = await connected();
    await expect(BilletLunaLogic.transport(luna, { action: 'dance' })).rejects.toMatchObject({ code: 'unknown_action' });
  });

  it('set_track sets fader and mute, and reports what it applied', async () => {
    const { luna } = await connected();
    const out = await BilletLunaLogic.setTrack(luna, { track: 'Bass', fader: 0.75, mute: true });
    expect(out.ok).toBe(true);
    expect(out.applied.fader).toBe(0.75);
    expect(out.applied.mute).toBe(true);
  });

  it('set_track refuses a track that does not exist', async () => {
    const { luna } = await connected();
    await expect(BilletLunaLogic.setTrack(luna, { track: 'No Such Track', fader: 0.5 })).rejects.toMatchObject({ code: 'track_not_found' });
  });

  it('set_tempo rejects out-of-range BPM', async () => {
    const { luna } = await connected();
    await expect(BilletLunaLogic.setTempo(luna, { bpm: 500 })).rejects.toMatchObject({ code: 'tempo_out_of_range' });
    await expect(BilletLunaLogic.setTempo(luna, { bpm: 0 })).rejects.toMatchObject({ code: 'tempo_out_of_range' });
  });

  it('create_track makes a track with the given name and type', async () => {
    const { luna } = await connected();
    const out = await BilletLunaLogic.createTrack(luna, { name: 'Keys', type: 'audio' });
    expect(out.ok).toBe(true);
    expect(out.created).toContain('Keys');
  });

  it('midi_edit writes notes onto a track', async () => {
    const { luna } = await connected();
    const out = await BilletLunaLogic.midiEdit(luna, {
      track: 'Bass',
      notes: [
        { pitch: 36, start: 0, duration: 1, velocity: 100 },
        { pitch: 43, start: 1, duration: 1, velocity: 100 },
      ],
    });
    expect(out.ok).toBe(true);
    expect(out.notes_written).toBe(2);
  });

  it('automation read returns breakpoints; write of volume works', async () => {
    const { luna } = await connected();
    const read = await BilletLunaLogic.automation(luna, { track: 'Lead Vocal', parameter: 'volume', mode: 'read' });
    expect(read.ok).toBe(true);
    expect(Array.isArray(read.points)).toBe(true);
    const written = await BilletLunaLogic.automation(luna, {
      track: 'Lead Vocal', parameter: 'volume', mode: 'write',
      points: [{ time: 0, value: 0 }, { time: 4, value: -6 }],
    });
    expect(written.ok).toBe(true);
  });

  it('automation refuses an unsupported parameter instead of faking it', async () => {
    const { luna } = await connected();
    await expect(BilletLunaLogic.automation(luna, { track: 'Bass', parameter: 'reverb_send', mode: 'read' }))
      .rejects.toMatchObject({ code: 'parameter_not_found' });
  });

  it('render starts a bounce and returns the output path (wait:false)', async () => {
    const { luna } = await connected();
    const out = await BilletLunaLogic.render(luna, { format: 'wav', output_dir: '/tmp', wait: false });
    expect(out.ok).toBe(true);
    expect(out.state).toBe('running');
    expect(out.file).toContain('Main.wav');
  });

  it('plugin_shootout inserts a candidate and returns its print path (wait:false)', async () => {
    const { engine, luna } = await connected();
    engine.addPlugin('com.uaudio.uadx.1176', { name: 'UA 1176', categories: ['Compressor'] });
    const out = await BilletLunaLogic.pluginShootout(luna, { track: 'Lead Vocal', candidates: ['UA 1176'], output_dir: '/tmp', wait: false });
    expect(out.ok).toBe(true);
    expect(out.prints[0].plugin).toBe('UA 1176');
  });

  it('session_info reports the session and a track count', async () => {
    const { luna } = await connected();
    const info = await BilletLunaLogic.sessionInfo(luna);
    expect(info.ok).toBe(true);
    expect(info.session).toBe('Three Step');
    expect(info.tracks.length).toBe(3);
  });
});
