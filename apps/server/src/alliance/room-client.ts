import type { AllianceRank, ChatMessage } from "@revolt/rules";
import type { Env } from "../env.ts";

/**
 * The RPC surface of the AllianceRoom Durable Object, declared here so code outside the DO needs no Workers
 * runtime types (tests run in Node).
 */
export interface RoomStub {
  memberChanged(accountId: string, rank: AllianceRank | null): Promise<void>;
  renamed(accountId: string, handle: string): Promise<void>;
  notify(type: "members_changed" | "help_changed" | "buildings_changed"): Promise<void>;
  /** One message the room still keeps, or null. */
  message(id: number): Promise<ChatMessage | null>;
  disband(): Promise<void>;
  fetch(req: Request): Promise<Response>;
}

/** The slice of `DurableObjectNamespace<AllianceRoom>` we use. */
export interface RoomNamespace {
  idFromName(name: string): unknown;
  get(id: never): RoomStub;
}

export interface RoomMember {
  readonly accountId: string;
  readonly handle: string;
  readonly rank: AllianceRank;
}

/** What the Worker asks of one alliance's room. */
export interface RoomApi {
  /** Hands an authenticated, membership-checked WebSocket upgrade to the room. */
  connect(req: Request, who: RoomMember): Promise<Response>;
  memberChanged(accountId: string, rank: AllianceRank | null): Promise<void>;
  /** A member chose a new name. */
  renamed(accountId: string, handle: string): Promise<void>;
  notify(type: "members_changed" | "help_changed" | "buildings_changed"): Promise<void>;
  /** One message the room still keeps, or null. */
  message(id: number): Promise<ChatMessage | null>;
  disband(): Promise<void>;
}

export const durableRoom = (env: Env, allianceId: string): RoomApi => {
  const stub = env.ALLIANCE_ROOM.get(env.ALLIANCE_ROOM.idFromName(allianceId) as never);
  return {
    connect: (req, who) => {
      const headers = new Headers(req.headers);
      headers.set("x-account-id", who.accountId);
      headers.set("x-handle", who.handle);
      headers.set("x-rank", who.rank);
      headers.set("x-alliance-id", allianceId);
      return stub.fetch(new Request(req.url, { headers }));
    },
    memberChanged: (accountId, rank) => stub.memberChanged(accountId, rank),
    renamed: (accountId, handle) => stub.renamed(accountId, handle),
    notify: (type) => stub.notify(type),
    message: (id) => stub.message(id),
    disband: () => stub.disband(),
  };
};
