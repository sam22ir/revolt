/** How far a camp has come, for its picture on the world map: a hideout, a camp, a stronghold, a kasbah. Looks only. */

/** The command post levels from which the camp takes its second, third and fourth look. */
export const CAMP_LOOK_FROM = [4, 7, 10] as const;

export const campLook = (hqLevel: number): number => 1 + CAMP_LOOK_FROM.filter((from) => hqLevel >= from).length;
