export const RESOURCE_IDS = ["food", "materiel", "funds", "support", "water", "fuel"] as const;

export type ResourceId = (typeof RESOURCE_IDS)[number];
