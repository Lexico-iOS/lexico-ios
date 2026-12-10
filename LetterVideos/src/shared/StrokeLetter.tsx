import React from 'react';
import {getLength, getPointAtLength} from '@remotion/paths';
import {Easing, interpolate} from 'remotion';
import {ramp} from './anim';

export const CORAL = '#E8501E';
const GUIDE = '#F6CDBB';
const START_GREEN = '#3DBE6B';

export type Stroke = {
	d: string; // path in the letter's own units
	start: number; // frame when the pen starts this stroke
	dur: number; // frames the stroke takes
};

/**
 * A letter that writes itself in the right stroke order:
 * a faint guide appears, a green dot shows where to start, then a pen tip draws each stroke.
 */
export const StrokeLetter: React.FC<{
	frame: number;
	x: number;
	y: number;
	width: number; // used to find the centre for the pulse
	height: number;
	strokes: Stroke[];
	guideAt: number; // frame when the faint guide fades in
	firstDotAt: number; // frame when the first green start dot appears
	scale?: number; // pulse
	lineWidth?: number;
}> = ({frame, x, y, width, height, strokes, guideAt, firstDotAt, scale = 1, lineWidth = 64}) => {
	const guide = ramp(frame, guideAt, guideAt + 12);
	const cx = width / 2;
	const cy = height / 2;

	return (
		<g transform={`translate(${x} ${y}) translate(${cx} ${cy}) scale(${scale}) translate(${-cx} ${-cy})`}>
			{/* Faint guide letter */}
			<g opacity={guide}>
				{strokes.map((s, i) => (
					<path key={i} d={s.d} stroke={GUIDE} strokeWidth={lineWidth} strokeLinecap="round" strokeLinejoin="round" fill="none" />
				))}
			</g>

			{/* Drawn strokes, each with a glossy highlight */}
			{strokes.map((s, i) => {
				const len = getLength(s.d);
				const p = interpolate(frame, [s.start, s.start + s.dur], [0, 1], {
					extrapolateLeft: 'clamp',
					extrapolateRight: 'clamp',
					easing: Easing.inOut(Easing.sin),
				});
				if (p <= 0) return null;
				const dash = {strokeDasharray: `${len} ${len}`, strokeDashoffset: len * (1 - p)};
				return (
					<g key={i}>
						<path d={s.d} stroke={CORAL} strokeWidth={lineWidth} strokeLinecap="round" strokeLinejoin="round" fill="none" style={dash} />
						<path
							d={s.d}
							stroke="#FFFFFF"
							strokeOpacity={0.35}
							strokeWidth={lineWidth * 0.22}
							strokeLinecap="round"
							strokeLinejoin="round"
							fill="none"
							transform="translate(-8 -9)"
							style={dash}
						/>
					</g>
				);
			})}

			{/* Green "start here" dot for each stroke, shown just before and while it is drawn */}
			{strokes.map((s, i) => {
				const showAt = i === 0 ? firstDotAt : s.start - 9;
				const fade = Math.min(ramp(frame, showAt, showAt + 6), 1 - ramp(frame, s.start + s.dur, s.start + s.dur + 8));
				if (fade <= 0) return null;
				const pt = getPointAtLength(s.d, 0);
				const breathe = 1 + 0.12 * Math.sin(((frame - showAt) / 30) * Math.PI * 3);
				return (
					<g key={`dot-${i}`} opacity={fade} transform={`translate(${pt.x} ${pt.y}) scale(${(0.6 + 0.4 * fade) * breathe})`}>
						<circle r={23} fill={START_GREEN} />
						<circle r={23} fill="none" stroke="#FFFFFF" strokeWidth={5} />
					</g>
				);
			})}

			{/* Pen tip that leads the stroke being drawn */}
			{strokes.map((s, i) => {
				if (frame < s.start || frame > s.start + s.dur + 4) return null;
				const len = getLength(s.d);
				const p = interpolate(frame, [s.start, s.start + s.dur], [0, 1], {
					extrapolateLeft: 'clamp',
					extrapolateRight: 'clamp',
					easing: Easing.inOut(Easing.sin),
				});
				const pt = getPointAtLength(s.d, len * p);
				const fadeOut = 1 - ramp(frame, s.start + s.dur, s.start + s.dur + 4);
				return (
					<g key={`tip-${i}`} opacity={fadeOut} transform={`translate(${pt.x} ${pt.y})`}>
						<circle r={19} fill="#FFFFFF" />
						<circle r={19} fill="none" stroke={CORAL} strokeWidth={6} />
					</g>
				);
			})}
		</g>
	);
};

/** A little burst of stars (for "well done" moments). */
export const Sparkles: React.FC<{frame: number; at: number; x: number; y: number; radius?: number; count?: number}> = ({
	frame,
	at,
	x,
	y,
	radius = 260,
	count = 9,
}) => {
	const t = (frame - at) / 30;
	if (t < 0 || t > 1.1) return null;
	const out = Easing.out(Easing.cubic)(Math.min(1, t / 0.8));
	const fade = t < 0.65 ? 1 : 1 - (t - 0.65) / 0.45;
	const colours = ['#FFC83D', '#FF8FA3', '#7CC6FF', '#FFC83D', '#8EDB7A'];
	return (
		<g transform={`translate(${x} ${y})`} opacity={Math.max(0, fade)}>
			{Array.from({length: count}).map((_, i) => {
				const a = (i / count) * Math.PI * 2 + 0.3;
				const r = radius * (0.55 + 0.45 * out) * (i % 2 ? 0.82 : 1);
				const s = (i % 2 ? 1.1 : 1.5) * (0.4 + 0.6 * out);
				return (
					<path
						key={i}
						d="M 0 -26 C 4 -6 6 -4 26 0 C 6 4 4 6 0 26 C -4 6 -6 4 -26 0 C -6 -4 -4 -6 0 -26 Z"
						fill={colours[i % colours.length]}
						transform={`translate(${Math.cos(a) * r} ${Math.sin(a) * r}) scale(${s}) rotate(${t * 120})`}
					/>
				);
			})}
		</g>
	);
};
