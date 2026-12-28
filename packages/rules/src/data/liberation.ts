/**
 * Placeholder balance. A liberated region adds this fraction to every producer's output,
 * server-wide (GDD §4.5); the total is capped so a fully liberated map stays bounded.
 */
export const LIBERATION_BONUS_PER_REGION = 0.01;
export const LIBERATION_BONUS_CAP = 0.2;

/**
 * The army strikes back: a freed region stays free this long, and every victory of the movement inside it pushes the army's return
 * further away, never more than the same time ahead. When nobody fights there any more, its stronghold is manned again.
 */
export const LIBERATION_HOLD_MS = 4 * 86_400_000;
export const LIBERATION_HOLD_PER_WIN_MS = 8 * 3_600_000;
