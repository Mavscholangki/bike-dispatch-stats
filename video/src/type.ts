import { useLayoutEffect } from 'react';
import { cancelRender, continueRender, delayRender } from 'remotion';

// Each language subset is a local WOFF2 file. Wait for the characters in
// this frame, including caption text that has just entered the composition.
export function useTypesetting(frame: number) {
  useLayoutEffect(() => {
    const handle = delayRender('Typesetting frame ' + frame);
    document.documentElement.getBoundingClientRect();
    document.fonts.ready.then(() => continueRender(handle)).catch(cancelRender);
  }, [frame]);
}
