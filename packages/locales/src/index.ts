// The game's text in en, fr and ar, shared by the Godot export (`pnpm godot:export` writes apps/godot/locale/*.po) and the
// legacy Phaser client. Pure data and helpers: no engine, no DOM, no i18n library.
export { ar } from "./locales/ar.ts";
export { en } from "./locales/en.ts";
export { fr } from "./locales/fr.ts";
export type { LocaleShape } from "./locale-shape.ts";
export { detectLanguage, isLanguage, LANGUAGES, numberLocale, textDirection, type Language } from "./languages.ts";
export { bgKey, bgKeys } from "./bg-keys.ts";
export { buildPo, flattenLocale, PO_LANGUAGES, toGodotPlaceholders, type PoLanguage } from "./export-po.ts";
