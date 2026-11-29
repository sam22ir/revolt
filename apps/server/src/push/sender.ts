/** One notification, already in the receiving device's language. */
export interface PushMessage {
  readonly title: string;
  readonly body: string;
  /** Free-form string data the game reads when the notification is opened. */
  readonly data: Readonly<Record<string, string>>;
}

/** Sends one message to many devices. Resolves with the tokens the provider says are dead (uninstalled), so they can be dropped. */
export interface PushSender {
  send(tokens: readonly string[], message: PushMessage): Promise<string[]>;
}
