import React from 'react';
import {FPS} from '../shared/anim';

// Danny the dog (a beagle), sitting and facing the child.
// Drawn in soft flat shapes with no outlines. Local units: x −210…210, y −480 (top of head)…0 (ground).

const TAN = '#E2A25E';
const TAN_DARK = '#C9843F';
const BROWN = '#8A5532';
const WHITE = '#FFF9F0';
const EDGE = '#E9D8C2';
const DARK = '#2B1E1A';
const PINK = '#F59AA0';
const COLLAR = '#3D7BE8';
const GOLD = '#FFC83D';

export type DannyPose = {
	look?: number; // pupils: −1 left … 1 right
	headTilt?: number; // degrees (+ = towards the right)
	happy?: number; // 0 … 1: open panting smile, eyebrows up, faster tail
	wave?: number; // 0 … 1: right front paw raised
	hop?: number; // pixels up
	squash?: number; // + squashed, − stretched
};

// Moments (frames) when Danny blinks.
const BLINKS = [40, 128, 215, 296, 371, 455, 530, 610, 690];

const eyeOpenness = (frame: number) => {
	let open = 1;
	for (const b of BLINKS) {
		const d = frame - b;
		if (d >= 0 && d < 3) open = Math.min(open, 1 - d / 3);
		else if (d >= 3 && d < 4) open = 0;
		else if (d >= 4 && d <= 7) open = Math.min(open, (d - 4) / 3);
	}
	return open;
};

export const Danny: React.FC<{frame: number; x: number; y: number; scale?: number; tag: string; tagFont: string} & DannyPose> = ({
	frame,
	x,
	y,
	scale = 1,
	tag,
	tagFont,
	look = 0,
	headTilt = 0,
	happy = 0,
	wave = 0,
	hop = 0,
	squash = 0,
}) => {
	const t = frame / FPS;
	const tail = Math.sin(t * Math.PI * 2 * (1.6 + happy * 1.4)) * (12 + happy * 10);
	const breathe = Math.sin(t * Math.PI * 2 * 0.45) * 0.012;
	const earOut = Math.min(28, hop * 0.55) + happy * 4 + Math.sin(t * Math.PI * 2 * 0.45 - 0.6) * 2;
	const open = eyeOpenness(frame);
	const pawSwing = wave > 0.85 ? Math.sin(t * Math.PI * 2 * 2.2) * 14 : 0;
	const paw = -wave * 150 + pawSwing;
	const brow = happy * 7;

	return (
		<g transform={`translate(${x} ${y})`}>
			{/* Shadow stays on the ground and shrinks when Danny hops */}
			<ellipse cx={0} cy={2} rx={175 * scale * (1 - Math.min(hop, 120) / 400)} ry={22 * scale} fill="#4E7A35" opacity={0.16} />

			<g transform={`translate(0 ${-hop}) scale(${scale * (1 + squash)} ${scale * (1 - squash + breathe)})`}>
				{/* Tail */}
				<g transform={`rotate(${tail} 92 -118)`}>
					<path d="M 92 -118 C 142 -138 162 -190 152 -236" stroke={TAN} strokeWidth={30} strokeLinecap="round" fill="none" />
					<circle cx={152} cy={-236} r={15} fill={WHITE} />
				</g>

				{/* Back legs */}
				<ellipse cx={-108} cy={-62} rx={72} ry={60} fill={TAN} />
				<ellipse cx={108} cy={-62} rx={72} ry={60} fill={TAN} />
				<ellipse cx={-128} cy={-15} rx={50} ry={19} fill={WHITE} />
				<ellipse cx={128} cy={-15} rx={50} ry={19} fill={WHITE} />

				{/* Body, brown saddle and white chest */}
				<path d="M -72 -262 C -128 -236 -140 -120 -118 -44 C -96 4 96 4 118 -44 C 140 -120 128 -236 72 -262 Z" fill={TAN} />
				<path d="M -112 -190 C -132 -140 -130 -80 -112 -46 L -70 -60 C -82 -110 -80 -170 -62 -232 Z" fill={BROWN} />
				<path d="M 112 -190 C 132 -140 130 -80 112 -46 L 70 -60 C 82 -110 80 -170 62 -232 Z" fill={BROWN} />
				<path d="M -58 -258 C -86 -190 -78 -70 -46 -12 L 46 -12 C 78 -70 86 -190 58 -258 Z" fill={WHITE} />

				{/* Left front leg */}
				<rect x={-76} y={-152} width={46} height={142} rx={23} fill={WHITE} stroke={EDGE} strokeWidth={4} />
				<ellipse cx={-55} cy={-13} rx={35} ry={17} fill={WHITE} stroke={EDGE} strokeWidth={4} />
				<path d="M -62 -16 v -9 M -48 -16 v -9" stroke={EDGE} strokeWidth={4} strokeLinecap="round" />

				{/* Collar with a "D" tag */}
				<path d="M -82 -272 Q 0 -228 82 -272 L 78 -248 Q 0 -204 -78 -248 Z" fill={COLLAR} />
				<circle cx={0} cy={-205} r={28} fill={GOLD} />
				<circle cx={0} cy={-205} r={22} fill="none" stroke="#E5A92A" strokeWidth={3} />
				<text x={0} y={-193} textAnchor="middle" fontFamily={tagFont} fontWeight={700} fontSize={34} fill="#B23A12">
					{tag}
				</text>

				{/* Head (tilts around the neck) */}
				<g transform={`rotate(${headTilt} 0 -262) translate(0 ${-happy * 3})`}>
					<path d="M 0 -478 C 98 -478 124 -414 122 -362 C 120 -300 78 -262 0 -262 C -78 -262 -120 -300 -122 -362 C -124 -414 -98 -478 0 -478 Z" fill={TAN} />
					<ellipse cx={-52} cy={-446} rx={34} ry={14} fill="#FFFFFF" opacity={0.2} transform="rotate(-18 -52 -446)" />
					<path d="M -12 -462 C -6 -468 6 -468 12 -462 L 24 -376 C 72 -364 86 -312 62 -284 C 42 -262 -42 -262 -62 -284 C -86 -312 -72 -364 -24 -376 Z" fill={WHITE} />

					{/* Ears flop outwards when he hops */}
					<g transform={`rotate(${earOut} -90 -410)`}>
						<path d="M -84 -420 C -138 -416 -160 -330 -148 -266 C -140 -234 -100 -236 -96 -268 C -92 -310 -78 -372 -84 -420 Z" fill={BROWN} />
						<path d="M -100 -380 C -118 -350 -124 -306 -118 -276" stroke={TAN_DARK} strokeWidth={6} strokeLinecap="round" fill="none" opacity={0.5} />
					</g>
					<g transform={`rotate(${-earOut} 90 -410)`}>
						<path d="M 84 -420 C 138 -416 160 -330 148 -266 C 140 -234 100 -236 96 -268 C 92 -310 78 -372 84 -420 Z" fill={BROWN} />
						<path d="M 100 -380 C 118 -350 124 -306 118 -276" stroke={TAN_DARK} strokeWidth={6} strokeLinecap="round" fill="none" opacity={0.5} />
					</g>

					{/* Eyebrows */}
					<rect x={-64} y={-418 - brow} width={28} height={9} rx={4.5} fill={BROWN} transform={`rotate(-8 -50 ${-414 - brow})`} />
					<rect x={36} y={-418 - brow} width={28} height={9} rx={4.5} fill={BROWN} transform={`rotate(8 50 ${-414 - brow})`} />

					{/* Eyes */}
					{[-48, 48].map((cx) => {
						const ex = cx + look * 6;
						const cy = -372;
						if (open < 0.25) {
							return <path key={cx} d={`M ${ex - 15} ${cy} Q ${ex} ${cy + 9} ${ex + 15} ${cy}`} stroke={DARK} strokeWidth={5} strokeLinecap="round" fill="none" />;
						}
						return (
							<g key={cx}>
								<ellipse cx={ex} cy={cy} rx={16} ry={20 * open} fill={DARK} />
								<circle cx={ex - 4.5} cy={cy - 7 * open} r={5.8} fill="#FFFFFF" />
								<circle cx={ex + 5} cy={cy + 5 * open} r={2.6} fill="#FFFFFF" opacity={0.9} />
							</g>
						);
					})}

					{/* Cheeks */}
					<ellipse cx={-82} cy={-322} rx={18} ry={10} fill={PINK} opacity={0.55} />
					<ellipse cx={82} cy={-322} rx={18} ry={10} fill={PINK} opacity={0.55} />

					{/* Mouth: closed smile, or an open panting smile with a tongue */}
					{happy > 0.06 ? (
						<g>
							<clipPath id="danny-mouth">
								<path d={`M -26 -298 Q 0 -306 26 -298 Q 24 ${-298 + 46 * happy} 0 ${-296 + 50 * happy} Q -24 ${-298 + 46 * happy} -26 -298 Z`} />
							</clipPath>
							<path d={`M -26 -298 Q 0 -306 26 -298 Q 24 ${-298 + 46 * happy} 0 ${-296 + 50 * happy} Q -24 ${-298 + 46 * happy} -26 -298 Z`} fill="#7B2C2C" />
							<ellipse cx={0} cy={-294 + 40 * happy} rx={16} ry={16 * happy} fill="#F2788A" clipPath="url(#danny-mouth)" />
							<path d="M 0 -312 L 0 -302" stroke={DARK} strokeWidth={5} strokeLinecap="round" />
						</g>
					) : (
						<path d="M 0 -312 L 0 -300 M -24 -298 Q -12 -286 0 -300 Q 12 -286 24 -298" stroke={DARK} strokeWidth={5} strokeLinecap="round" fill="none" />
					)}

					{/* Nose */}
					<path d="M -22 -336 C -22 -352 22 -352 22 -336 C 22 -320 7 -312 0 -312 C -7 -312 -22 -320 -22 -336 Z" fill={DARK} />
					<ellipse cx={-7} cy={-342} rx={7} ry={4} fill="#FFFFFF" opacity={0.55} />
				</g>

				{/* Right front leg: raises to wave */}
				<g transform={`rotate(${paw} 53 -150)`}>
					<rect x={30} y={-152} width={46} height={142} rx={23} fill={WHITE} stroke={EDGE} strokeWidth={4} />
					<ellipse cx={55} cy={-13} rx={35} ry={17} fill={WHITE} stroke={EDGE} strokeWidth={4} />
					<path d="M 48 -16 v -9 M 62 -16 v -9" stroke={EDGE} strokeWidth={4} strokeLinecap="round" />
					{/* Pink paw pads show when the paw is raised towards us */}
					<g opacity={Math.min(1, wave * 1.5)}>
						<ellipse cx={55} cy={-20} rx={15} ry={11} fill={PINK} />
						<circle cx={39} cy={-38} r={6} fill={PINK} />
						<circle cx={55} cy={-43} r={6} fill={PINK} />
						<circle cx={71} cy={-38} r={6} fill={PINK} />
					</g>
				</g>
			</g>
		</g>
	);
};
