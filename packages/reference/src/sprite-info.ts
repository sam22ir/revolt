import manifest from "../../../apps/godot/art/manifest.json";

/** Sprite size and measured ground anchors (px of the shipped WebP), written by `pnpm art:process`. */
export interface SpriteInfo {
  readonly w: number;
  readonly h: number;
  readonly bottom: { readonly x: number; readonly y: number };
  readonly left: { readonly x: number; readonly y: number };
  readonly right: { readonly x: number; readonly y: number };
}

/** The art manifest (`apps/godot/art/manifest.json`): every processed sprite by key, such as `buildings/hq`. */
export const spriteManifest = manifest as Readonly<Record<string, SpriteInfo>>;

export const spriteInfo = (key: string): SpriteInfo => {
  const info = spriteManifest[key];
  if (info === undefined) throw new Error(`no art for ${key}; run pnpm art:process`);
  return info;
};
