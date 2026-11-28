import { canKick, canPerform, demotedRank, promotedRank, type AllianceMemberView, type AllianceView, type MarchState, type RallyView } from "@revolt/rules";

/** The routes that act on one member, named by handle. */
export const MEMBER_ACTIONS = ["kick", "promote", "demote", "transfer"] as const;
export type MemberAction = (typeof MEMBER_ACTIONS)[number];

/** Which of the four member actions the viewer's rank allows on this member. */
export const memberActions = (viewer: AllianceView["myRank"], member: AllianceMemberView): MemberAction[] => {
  if (member.me) return [];
  const out: MemberAction[] = [];
  if (canKick(viewer, member.rank)) out.push("kick");
  if (canPerform(viewer, "promote") && promotedRank(member.rank) !== null) out.push("promote");
  if (canPerform(viewer, "demote") && demotedRank(member.rank) !== null) out.push("demote");
  if (canPerform(viewer, "transfer")) out.push("transfer");
  return out;
};

/** A rally can be joined while it gathers and while it has room. */
export const canJoinRally = (r: RallyView, now: number): boolean => !r.joined && now < r.gatherUntil && r.participants < r.maxParticipants;

export type MarchStage = "gathering" | "outbound" | "fighting" | "returning";

/**
 * Where a march of the player's base is: waiting for its rally to gather, out, waiting for its battle
 * result, or coming home. A rally's troops leave home when it starts but only march at `departAt`.
 */
export const marchStage = (m: MarchState, now: number): MarchStage => {
  if (m.outcome !== null) return "returning";
  if (m.rallyId !== undefined && now < m.departAt) return "gathering";
  return now < m.arriveAt ? "outbound" : "fighting";
};
