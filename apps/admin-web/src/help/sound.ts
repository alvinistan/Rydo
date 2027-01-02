let context: AudioContext | undefined;

/** False while the browser still waits for a first click on the page. */
export const canSound = () => context?.state === "running";

/** Browsers allow sound only after the person has clicked somewhere. */
export async function allowSound() {
  if (typeof AudioContext === "undefined") return false;
  context ??= new AudioContext();
  // It can wait for a click for ever, so nobody waits for it here.
  await Promise.race([context.resume().catch(() => undefined), new Promise((done) => setTimeout(done, 300))]);
  return canSound();
}

/** Two tones, twice. Made here, so that no file has to load in an emergency. */
export function sound() {
  if (!context || !canSound()) return;
  for (const [start, pitch] of [[0, 880], [0.25, 660], [0.6, 880], [0.85, 660]] as const) {
    const tone = context.createOscillator();
    const volume = context.createGain();
    const at = context.currentTime + start;
    tone.type = "square";
    tone.frequency.value = pitch;
    volume.gain.setValueAtTime(0.25, at);
    volume.gain.exponentialRampToValueAtTime(0.001, at + 0.24);
    tone.connect(volume).connect(context.destination);
    tone.start(at);
    tone.stop(at + 0.25);
  }
}
