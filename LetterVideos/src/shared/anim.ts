import {Easing, interpolate, spring} from 'remotion';

export const FPS = 30;

/** Seconds → frames. */
export const sec = (s: number) => Math.round(s * FPS);

export const clamp01 = (x: number) => Math.min(1, Math.max(0, x));

/** 0 → 1 between two frames, eased. */
export const ramp = (frame: number, start: number, end: number, easing = Easing.inOut(Easing.cubic)) =>
	interpolate(frame, [start, end], [0, 1], {extrapolateLeft: 'clamp', extrapolateRight: 'clamp', easing});

/** Rises to 1 at `start`, stays, and falls back to 0 at `end` (all in frames). */
export const hold = (frame: number, start: number, end: number, fade = 8) =>
	Math.min(ramp(frame, start, start + fade), 1 - ramp(frame, end - fade, end));

/** A springy 0 → 1 pop that starts at `start`. */
export const popIn = (frame: number, start: number) =>
	frame < start ? 0 : spring({frame: frame - start, fps: FPS, config: {damping: 11, stiffness: 170, mass: 0.7}});

/** A short squash-and-bounce wobble around 1, starting at `start`. */
export const pulse = (frame: number, start: number, amount = 0.14) => {
	const t = (frame - start) / FPS;
	if (t < 0 || t > 0.9) return 1;
	return 1 + amount * Math.sin(t * Math.PI * 4.5) * Math.exp(-t * 5);
};

/** A hop: up and back down over `length` seconds, starting at `start`. Returns pixels up. */
export const hop = (frame: number, start: number, height = 40, length = 0.45) => {
	const t = (frame - start) / FPS / length;
	return t < 0 || t > 1 ? 0 : Math.sin(Math.PI * t) * height;
};

/** Landing squash after a hop or jump ends at `land` (+ = squashed). */
export const landSquash = (frame: number, land: number, amount = 0.12) => {
	const t = (frame - land) / FPS;
	return t < 0 || t > 0.7 ? 0 : amount * Math.exp(-t * 7) * Math.cos(t * 22);
};
