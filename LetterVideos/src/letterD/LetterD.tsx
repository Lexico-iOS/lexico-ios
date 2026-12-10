import React from 'react';
import {AbsoluteFill, Audio, Easing, Sequence, interpolate, staticFile, useCurrentFrame} from 'remotion';
import {loadFont} from '@remotion/google-fonts/Andika';
import {Danny} from '../characters/Danny';
import {Meadow} from '../shared/Meadow';
import {Sparkles, StrokeLetter} from '../shared/StrokeLetter';
import {WordCard} from '../shared/WordCard';
import {hold, hop, landSquash, popIn, pulse, ramp, sec} from '../shared/anim';
import lines from './lines.json';

const {fontFamily} = loadFont('normal', {weights: ['700'], subsets: ['latin']});

// ── Timeline (seconds). Built from the real length of each spoken line, so the pictures match the voice. ──
const T = (() => {
	const enter = 0.5;
	const land = 1.35;
	const hello = 1.8;
	const isdog = hello + lines.hello + 0.45;
	const move = isdog + lines.isdog + 0.15; // Danny hops aside to make room for the letters
	const look = move + 0.55;
	const bigDot = look + 0.3;
	const bigS1 = bigDot + 0.45;
	const bigS2 = bigS1 + 0.7 + 0.3;
	const bigDone = bigS2 + 1.3;
	const bigD = bigS1 + 0.15;
	const littleDot = bigDone + 0.5;
	const bowl = littleDot + 0.45;
	const stem = bowl + 1.0 + 0.25;
	const littleDone = stem + 0.6;
	const littleD = bowl + 0.1;
	const starts = littleDone + 0.7;
	const card = starts + 0.05;
	const d1 = starts + lines.starts + 0.55;
	const d2 = d1 + 0.8;
	const dogword = d2 + 0.8;
	const bye = dogword + lines.dogword + 1.0;
	const play = bye + lines.bye + 0.45;
	const end = play + lines.play + 0.9;
	return {enter, land, hello, isdog, move, look, bigDot, bigS1, bigS2, bigDone, bigD, littleDot, bowl, stem, littleDone, littleD, starts, card, d1, d2, dogword, bye, play, end};
})();

export const LETTER_D_FRAMES = sec(T.end);

// Narration clips: [file key, start time]
const SPEECH: [keyof typeof lines, number][] = [
	['hello', T.hello],
	['isdog', T.isdog],
	['bigD', T.bigD],
	['littleD', T.littleD],
	['starts', T.starts],
	['d1', T.d1],
	['d2', T.d2],
	['dogword', T.dogword],
	['bye', T.bye],
	['play', T.play],
];

const isSpeaking = (frame: number) => SPEECH.some(([k, s]) => frame >= sec(s) - 3 && frame <= sec(s + lines[k]) + 3);

// Sound effects: [file, start time, volume]
const SFX: [string, number, number][] = [
	['whoosh', T.enter, 0.5],
	['pop', T.land, 0.7],
	['whoosh', T.move, 0.35],
	['shimmer', T.bigS1, 0.35],
	['shimmer', T.bigS2, 0.35],
	['sparkle', T.bigDone, 0.55],
	['shimmer', T.bowl, 0.35],
	['shimmer', T.stem, 0.3],
	['sparkle', T.littleDone, 0.55],
	['pop', T.card, 0.7],
	['boing', T.dogword + 0.15, 0.55],
	['sparkle', T.play, 0.6],
];

// Letter shapes (units: pixels). Big D is 260 × 380, little d is 195 × 380.
const BIG_D = {x: 930, y: 250, w: 260, h: 380};
const LITTLE_D = {x: 1330, y: 250, w: 195, h: 380};

export const LetterD: React.FC = () => {
	const frame = useCurrentFrame();
	const f = (s: number) => sec(s);

	// ── Danny ──
	const enterP = ramp(frame, f(T.enter), f(T.land), Easing.out(Easing.quad));
	const moveP = ramp(frame, f(T.move), f(T.move + 0.5), Easing.inOut(Easing.quad));
	const dannyX = interpolate(enterP, [0, 1], [-260, 860]) + interpolate(moveP, [0, 1], [0, -340]);
	const enterHop = frame >= f(T.enter) && frame < f(T.land) ? Math.sin(Math.PI * enterP) * 170 : 0;
	const moveHop = moveP > 0 && moveP < 1 ? Math.sin(Math.PI * moveP) * 110 : 0;
	const waveHello = hold(frame, f(T.hello - 0.1), f(T.hello + lines.hello + 0.1), 9);
	const waveBye = hold(frame, f(T.bye - 0.1), f(T.bye + lines.bye + 0.2), 9);
	const happy = Math.max(
		0.35 * hold(frame, f(T.hello), f(T.hello + lines.hello)),
		hold(frame, f(T.isdog), f(T.isdog + lines.isdog + 0.3), 6),
		0.8 * hold(frame, f(T.bigDone), f(T.bigDone + 0.9), 5),
		0.8 * hold(frame, f(T.littleDone), f(T.littleDone + 0.9), 5),
		hold(frame, f(T.dogword), f(T.dogword + 1.0), 5),
		0.6 * hold(frame, f(T.bye), f(T.bye + lines.bye)),
		hold(frame, f(T.play), f(T.end), 6),
	);
	const lookAtLetters = hold(frame, f(T.look), f(T.bye - 0.2), 10);
	const headTilt = 8 * lookAtLetters + 5 * Math.sin((frame / 30) * Math.PI * 0.5) * (1 - lookAtLetters) * (frame > f(T.land) ? 1 : 0);
	const dannyHop =
		enterHop +
		moveHop +
		hop(frame, f(T.isdog + 0.55), 45, 0.42) +
		hop(frame, f(T.dogword + 0.15), 70, 0.5) +
		hop(frame, f(T.play + 0.1), 55, 0.45) +
		hop(frame, f(T.play + 0.65), 40, 0.4);
	const squash =
		landSquash(frame, f(T.land), 0.14) +
		landSquash(frame, f(T.move + 0.5), 0.1) +
		landSquash(frame, f(T.isdog + 0.97), 0.08) +
		landSquash(frame, f(T.dogword + 0.65), 0.1) +
		landSquash(frame, f(T.play + 1.05), 0.08);

	// ── Letters ──
	const bigScale =
		pulse(frame, f(T.bigDone), 0.1) * pulse(frame, f(T.d1), 0.13) * pulse(frame, f(T.play + 0.1), 0.08);
	const littleScale =
		pulse(frame, f(T.littleDone), 0.1) * pulse(frame, f(T.d2), 0.13) * pulse(frame, f(T.play + 0.25), 0.08);

	// ── Word card ──
	const cardIn = popIn(frame, f(T.card));
	const cardScale = pulse(frame, f(T.dogword), 0.12) * pulse(frame, f(T.play + 0.4), 0.08);
	const cardFirst = pulse(frame, f(T.d1), 0.18) * pulse(frame, f(T.d2), 0.18);

	// ── Fades ──
	const fadeIn = 1 - ramp(frame, 0, f(0.6));
	const fadeOut = ramp(frame, f(T.end - 0.8), f(T.end));

	return (
		<AbsoluteFill style={{backgroundColor: '#FFF8EE'}}>
			<Meadow frame={frame} />
			<svg width={1920} height={1080} viewBox="0 0 1920 1080" style={{position: 'absolute', inset: 0}}>
				<StrokeLetter
					frame={frame}
					x={BIG_D.x}
					y={BIG_D.y}
					width={BIG_D.w}
					height={BIG_D.h}
					guideAt={f(T.look)}
					firstDotAt={f(T.bigDot)}
					scale={bigScale}
					strokes={[
						{d: 'M 0 0 L 0 380', start: f(T.bigS1), dur: f(0.7)},
						{d: 'M 0 0 L 70 0 C 230 0 260 110 260 190 C 260 270 230 380 70 380 L 0 380', start: f(T.bigS2), dur: f(1.3)},
					]}
				/>
				<StrokeLetter
					frame={frame}
					x={LITTLE_D.x}
					y={LITTLE_D.y}
					width={LITTLE_D.w}
					height={LITTLE_D.h}
					guideAt={f(T.bigDone + 0.2)}
					firstDotAt={f(T.littleDot)}
					scale={littleScale}
					strokes={[
						{d: 'M 167 218 A 95 95 0 1 0 167 352', start: f(T.bowl), dur: f(1.0)},
						{d: 'M 195 0 L 195 380', start: f(T.stem), dur: f(0.6)},
					]}
				/>
				<Sparkles frame={frame} at={f(T.bigDone)} x={BIG_D.x + BIG_D.w / 2} y={BIG_D.y + BIG_D.h / 2} />
				<Sparkles frame={frame} at={f(T.littleDone)} x={LITTLE_D.x + LITTLE_D.w / 2} y={LITTLE_D.y + LITTLE_D.h / 2} />
				<WordCard x={1228} y={800} word="dog" font={fontFamily} appear={cardIn} scale={cardScale} firstScale={cardFirst} />
				<Sparkles frame={frame} at={f(T.dogword + 0.1)} x={1228} y={800} radius={300} count={11} />

				<Danny
					frame={frame}
					x={dannyX}
					y={905}
					tag="D"
					tagFont={fontFamily}
					look={lookAtLetters}
					headTilt={headTilt}
					happy={happy}
					wave={Math.max(waveHello, waveBye)}
					hop={dannyHop}
					squash={squash}
				/>
				<Sparkles frame={frame} at={f(T.play)} x={960} y={470} radius={620} count={14} />
			</svg>

			{/* Soft fade from and to cream */}
			<AbsoluteFill style={{backgroundColor: '#FFF8EE', opacity: Math.max(fadeIn, fadeOut)}} />

			{/* Sound */}
			<Audio
				src={staticFile('audio/music-gentle.wav')}
				volume={(fr) => {
					const base = isSpeaking(fr) ? 0.1 : 0.22;
					const edgeIn = interpolate(fr, [0, 20], [0, 1], {extrapolateRight: 'clamp'});
					const edgeOut = interpolate(fr, [f(T.end - 1.2), f(T.end)], [1, 0], {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'});
					return base * edgeIn * edgeOut;
				}}
			/>
			{SPEECH.map(([k, s]) => (
				<Sequence key={k} from={f(s)} durationInFrames={f(lines[k] + 0.4)} layout="none">
					<Audio src={staticFile(`audio/d-${k}.wav`)} />
				</Sequence>
			))}
			{SFX.map(([name, s, v], i) => (
				<Sequence key={`${name}-${i}`} from={f(s)} durationInFrames={f(2.6)} layout="none">
					<Audio src={staticFile(`audio/sfx-${name}.wav`)} volume={v} />
				</Sequence>
			))}
		</AbsoluteFill>
	);
};
