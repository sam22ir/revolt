import { DEFAULT_BACKGROUND, type BackgroundId } from "@revolt/rules";
import { ar, bgKeys, en, fr, type Language } from "@revolt/locales";

const LOCALES: Readonly<Record<Language, object>> = { en, fr, ar };

const lookup = (locale: object, key: string): string | undefined => {
  const v = key.split(".").reduce<unknown>((o, p) => (typeof o === "object" && o !== null ? (o as Record<string, unknown>)[p] : undefined), locale);
  return typeof v === "string" ? v : undefined;
};

/**
 * A key's text in `lang` with `{{name}}` placeholders filled from `vars`, preferring the background's own text (`bgKeys`), as the
 * Phaser client's i18next `t` and Godot's `Loc.t` do. Returns the key itself when no text exists, as i18next does.
 */
export const translate = (lang: Language, key: string, vars: Readonly<Record<string, unknown>> = {}, background: BackgroundId = DEFAULT_BACKGROUND): string => {
  for (const k of bgKeys(background, key)) {
    const text = lookup(LOCALES[lang], k);
    if (text !== undefined) return text.replace(/\{\{(\w+)\}\}/g, (m, name: string) => (name in vars ? String(vars[name]) : m));
  }
  return key;
};
