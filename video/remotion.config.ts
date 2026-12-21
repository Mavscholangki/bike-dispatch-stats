import { Config } from '@remotion/cli/config';
if (process.env.CHROME_BIN) Config.setBrowserExecutable(process.env.CHROME_BIN);
Config.setOverwriteOutput(true);
Config.setConcurrency(6);
Config.setVideoImageFormat('png');
Config.setColorSpace('bt709');
