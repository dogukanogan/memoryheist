/* Procedural mission audio. The sound control is the only entry point to AudioContext. */
(function () {
  "use strict";

  function createMissionAudio() {
    const Audio = window.AudioContext || window.webkitAudioContext;
    let context, master, ambience, tremolo, alarmGain;
    let enabled = false;
    let phase = "ready";
    let alarm = false;

    function oscillator(type, frequency, destination, volume) {
      const source = context.createOscillator();
      const gain = context.createGain();
      source.type = type;
      source.frequency.value = frequency;
      gain.gain.value = volume;
      source.connect(gain).connect(destination);
      source.start();
      return { source, gain };
    }

    function update() {
      if (!context) return;
      const now = context.currentTime;
      const running = phase === "playing";
      master.gain.setTargetAtTime(enabled ? .42 : 0, now, .05);
      ambience.gain.setTargetAtTime(running ? .075 : phase === "ready" ? .026 : 0, now, .16);
      alarmGain.gain.setTargetAtTime(running && alarm ? .046 : 0, now, .12);
      tremolo.frequency.setTargetAtTime(alarm ? 1.7 : .29, now, .24);
    }

    async function toggle() {
      if (!Audio) return false;
      if (!context) {
        context = new Audio();
        master = context.createGain();
        master.gain.value = 0;
        master.connect(context.destination);
        ambience = context.createGain();
        ambience.gain.value = 0;
        ambience.connect(master);
        oscillator("sine", 52, ambience, .7);
        oscillator("triangle", 105, ambience, .20);
        oscillator("sine", 156.6, ambience, .15);
        alarmGain = context.createGain();
        alarmGain.gain.value = 0;
        alarmGain.connect(master);
        const siren = oscillator("triangle", 255, alarmGain, .42);
        tremolo = oscillator("sine", .29, siren.source.frequency, 70).source;
      }
      if (enabled) {
        enabled = false;
        update();
        return false;
      }
      try {
        await context.resume();
        enabled = true;
        update();
      } catch {
        enabled = false;
      }
      return enabled;
    }

    function cue(name) {
      if (!enabled || context.state !== "running") return;
      const motifs = {
        start: [[0, 156, .18], [.09, 234, .24]],
        sprint: [[0, 115, .075]],
        key: [[0, 261.6, .18], [.09, 392, .20], [.19, 523.3, .40]],
        danger: [[0, 89, .18], [.14, 69, .2]],
        won: [[0, 261.6, .24], [.12, 392, .26], [.24, 523.3, .48]],
        lost: [[0, 165, .23], [.14, 98, .44]],
      };
      for (const [delay, frequency, duration] of motifs[name]) {
        const start = context.currentTime + delay;
        const source = context.createOscillator();
        const gain = context.createGain();
        source.type = name === "lost" || name === "danger" ? "triangle" : "sine";
        source.frequency.setValueAtTime(frequency, start);
        if (name === "sprint") source.frequency.exponentialRampToValueAtTime(58, start + duration);
        gain.gain.setValueAtTime(.001, start);
        gain.gain.exponentialRampToValueAtTime(name === "sprint" ? .08 : .23, start + .016);
        gain.gain.exponentialRampToValueAtTime(.001, start + duration);
        source.connect(gain).connect(master);
        source.start(start);
        source.stop(start + duration);
        source.onended = () => { source.disconnect(); gain.disconnect(); };
      }
    }

    function sync(nextPhase, hasKey) {
      if (phase === nextPhase && alarm === hasKey) return;
      phase = nextPhase;
      alarm = hasKey;
      update();
    }

    return { available: Boolean(Audio), toggle, cue, sync };
  }

  window.createMissionAudio = createMissionAudio;
})();
