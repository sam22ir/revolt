import type { Troops } from "@revolt/rules";
import { troopList as troopListIn } from "@revolt/reference";
import { activeBackground } from "../state/background.ts";
import { currentLanguage } from "../i18n/i18n.ts";

/** "4 Infantry, 3 Scouts", in the active language and background (`troopList` in @revolt/reference). */
export const troopList = (troops: Troops): string => troopListIn(currentLanguage(), troops, activeBackground());
