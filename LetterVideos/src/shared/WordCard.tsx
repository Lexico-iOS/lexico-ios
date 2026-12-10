import React from 'react';
import {CORAL} from './StrokeLetter';

const INK = '#4A2F23';

/** A white rounded card with one word; the first letter is in the letter colour. */
export const WordCard: React.FC<{
	x: number; // centre
	y: number; // centre
	word: string;
	font: string;
	appear: number; // 0 … 1+ (spring value)
	scale?: number; // pulse for the whole word
	firstScale?: number; // pulse for the first letter only
}> = ({x, y, word, font, appear, scale = 1, firstScale = 1}) => {
	if (appear <= 0) return null;
	const w = 440;
	const h = 190;
	const first = word.slice(0, 1);
	const rest = word.slice(1);
	// Where the first letter ends (Andika bold: first letter ≈ 0.6 em, the rest ≈ 0.58 em per letter).
	const split = -((0.6 + 0.58 * rest.length) * 150) / 2 + 0.6 * 150;
	return (
		<g transform={`translate(${x} ${y}) scale(${appear * scale})`} opacity={Math.min(1, appear * 1.6)}>
			<rect x={-w / 2 + 4} y={-h / 2 + 12} width={w} height={h} rx={44} fill="#3E6B2A" opacity={0.14} />
			<rect x={-w / 2} y={-h / 2} width={w} height={h} rx={44} fill="#FFFFFF" />
			{/* First letter and the rest are separate so the first letter can pulse on its own. */}
			<g transform={`translate(${split - 45} 0) scale(${firstScale}) translate(${45 - split} 0)`}>
				<text x={split} y={52} textAnchor="end" fontFamily={font} fontWeight={700} fontSize={150} fill={CORAL}>
					{first}
				</text>
			</g>
			<text x={split + 4} y={52} textAnchor="start" fontFamily={font} fontWeight={700} fontSize={150} fill={INK}>
				{rest}
			</text>
		</g>
	);
};
