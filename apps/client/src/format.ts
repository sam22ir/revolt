import { formatDuration as formatDurationIn } from "@revolt/reference";
import { currentLanguage } from "./i18n/i18n.ts";

export { formatAmount, formatReportTime } from "@revolt/reference";

/** Countdown text such as "1 h 5 min" or "42 s", in the active language (`formatDuration` in @revolt/reference). */
export const formatDuration = (ms: number): string => formatDurationIn(currentLanguage(), ms);
