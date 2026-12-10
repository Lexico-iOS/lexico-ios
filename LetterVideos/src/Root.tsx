import React from 'react';
import {Composition} from 'remotion';
import {LETTER_D_FRAMES, LetterD} from './letterD/LetterD';
import {FPS} from './shared/anim';

export const Root: React.FC = () => (
	<>
		<Composition id="LetterD" component={LetterD} durationInFrames={LETTER_D_FRAMES} fps={FPS} width={1920} height={1080} />
	</>
);
