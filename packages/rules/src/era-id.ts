/** The eras a server lives through, in order (era plan): the liberation struggle, then the modern era. */
export const ERA_IDS = ["liberation", "modern"] as const;

export type EraId = (typeof ERA_IDS)[number];

export const FIRST_ERA: EraId = "liberation";

export const isEraId = (v: unknown): v is EraId => ERA_IDS.some((id) => id === v);
