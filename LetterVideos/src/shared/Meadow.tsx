import React from 'react';

/** Calm background: soft sky, two drifting clouds, gentle hills and a few tiny flowers. Nothing else. */
export const Meadow: React.FC<{frame: number}> = ({frame}) => {
	const wrap = (x: number) => ((x + 300) % 2520) - 300;
	return (
		<svg width={1920} height={1080} viewBox="0 0 1920 1080" style={{position: 'absolute', inset: 0}}>
			<defs>
				<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
					<stop offset="0" stopColor="#C6E7FA" />
					<stop offset="0.72" stopColor="#EDF8F1" />
				</linearGradient>
				<linearGradient id="ground" x1="0" y1="0" x2="0" y2="1">
					<stop offset="0" stopColor="#C6E7A6" />
					<stop offset="1" stopColor="#AFD98B" />
				</linearGradient>
			</defs>
			<rect width={1920} height={1080} fill="url(#sky)" />
			<Cloud x={wrap(250 + frame * 0.35)} y={160} s={1.05} />
			<Cloud x={wrap(1560 + frame * 0.22)} y={115} s={0.78} />
			<path d="M0 770 C 320 708 640 736 960 758 C 1280 780 1560 708 1920 730 V1080 H0 Z" fill="#D7EFC1" />
			<path d="M0 862 C 420 828 820 848 1220 838 C 1520 830 1720 844 1920 836 V1080 H0 Z" fill="url(#ground)" />
			{[
				[150, 975, 1],
				[300, 1040, 0.8],
				[1700, 955, 0.9],
				[1820, 1030, 1.1],
			].map(([x, y, s], i) => (
				<Flower key={i} x={x} y={y} s={s} />
			))}
		</svg>
	);
};

const Cloud: React.FC<{x: number; y: number; s: number}> = ({x, y, s}) => (
	<g transform={`translate(${x} ${y}) scale(${s})`} fill="#FFFFFF" opacity={0.92}>
		<circle cx={-72} cy={12} r={50} />
		<circle cx={0} cy={-14} r={70} />
		<circle cx={76} cy={12} r={52} />
		<rect x={-122} y={10} width={246} height={52} rx={26} />
	</g>
);

const Flower: React.FC<{x: number; y: number; s: number}> = ({x, y, s}) => (
	<g transform={`translate(${x} ${y}) scale(${s})`}>
		{[0, 72, 144, 216, 288].map((a) => (
			<circle key={a} cx={9 * Math.cos((a * Math.PI) / 180)} cy={9 * Math.sin((a * Math.PI) / 180)} r={7} fill="#FFFFFF" />
		))}
		<circle r={5.5} fill="#FFC94A" />
	</g>
);
