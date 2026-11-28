// TypeScript reference versions of the client logic the Godot ports are checked against: the golden fixtures in
// apps/godot/data/*-fixtures.json are written from these (pnpm godot:export). Pure: no engine, no DOM, no i18n library.
export { canJoinRally, marchStage, MEMBER_ACTIONS, memberActions, type MarchStage, type MemberAction } from "./alliance-actions.ts";
export { clockTime, formatAmount, formatDuration, formatReportTime, troopList } from "./format.ts";
export { translate } from "./text.ts";
