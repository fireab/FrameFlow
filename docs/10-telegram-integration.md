# Telegram integration (BYOT)

FrameFlow has no backend. "Bring your own Telegram" means: the user creates
their own bot via Telegram's BotFather, and that bot's chat becomes their
entire storage backend. `lib/services/telegram/` is a thin, typed wrapper
around the subset of the Bot API this actually requires.

## Two layers

- **`TelegramClient`** (`telegram_client.dart`) — low-level transport. Builds
  the per-token base URL, unwraps Telegram's `{ok, result}` /
  `{ok:false, error_code, description, parameters}` envelope into either a
  return value or a typed exception, and owns all retry logic.
- **`TelegramApi`** (`telegram_api.dart`) — typed façade over the specific
  methods FrameFlow calls. Nothing else in the app touches `TelegramClient`
  or `Dio` directly.

## Methods actually used

| Method | Called from | Purpose |
|---|---|---|
| `getMe` | Onboarding connect step | Validate the token is real before anything else |
| `getUpdates` (via `discoverChatId`) | Onboarding connect step | Long-poll until the user has messaged the bot, to learn the chat id |
| `getChat` | Connect step, restore, backup | Fetch chat display name; check for a pinned document |
| `sendDocument` | Sync queue, backup | Upload an encrypted photo `.bin` or the backup blob |
| `getFile` (via `getFileDownloadUrl`) | Viewing an unlocked photo, restore | Resolve a `file_id` to a downloadable URL |
| `pinChatMessage` / `unpinChatMessage` | Backup | Keep exactly one backup message pinned |
| `deleteMessage` | Backup | Clean up the previous backup message after a new one is pinned |

## Why a bot has to be messaged first

Telegram's platform rule: a bot cannot initiate a conversation with a user —
it can only reply within a chat the user has already started. This is *why*
`discoverChatId()` exists as a long-poll (up to 5 minutes) on `getUpdates`
rather than the app simply asking "what's my chat id" directly — there's no
such call. The user has to send the bot any message first, which is exactly
why the onboarding bot-setup guide's step 5 exists (see
[`09-onboarding.md`](09-onboarding.md)) and why "test my token, it's not
working" was a real support issue during development before that guidance
was added.

## Error handling and retry (`TelegramClient._requestWithRetry`)

Every request goes through the same retry loop, up to 5 attempts by
default:

- **429 (rate limited)**: Telegram's response includes `retry_after` in
  seconds — the client waits exactly that long before retrying, not a
  generic backoff. This is Telegram's own instruction, not a guess.
- **5xx / transient network failure**: retried under the same
  `ExponentialBackoff` used by the sync queue (30s base, ×2, capped 6h,
  jittered) — see [`05-sync.md`](05-sync.md).
- **401/403**: `TelegramAuthException` — the token is invalid or revoked.
  Not retried; surfaced to the caller immediately (e.g. "Test connection"
  shows this as a clear error rather than spinning for 5 attempts on a
  token that will never work).
- **Any other 4xx**: `TelegramBadRequestException`, not retried — a
  malformed request won't succeed on retry either.

## Size limits

- **Upload**: photos are compressed to under 15MB before encryption
  (`AppConstants.compressedImageLimitBytes` — see
  [`04-capture-flow.md`](04-capture-flow.md)). The encrypted blob is
  slightly larger than the plaintext (nonce + tag + header overhead, a few
  dozen bytes), comfortably under Telegram's own document upload limits.
- **Download**: `getFileDownloadUrl()` checks the file size Telegram reports
  against `AppConstants.telegramGetFileLimitBytes` (20MB) *before*
  attempting a download, throwing `TelegramFileTooLargeException` up front
  rather than starting a download that Telegram's `getFile` endpoint would
  refuse anyway (Telegram bots cannot fetch files over 20MB regardless of
  who uploaded them).

## What's never sent to Telegram

Nothing about this integration ever transmits the AES encryption key or
plaintext photo bytes. Every `sendDocument` call already has encrypted bytes
in hand by the time it's called — see [`03-encryption.md`](03-encryption.md)
for exactly where encryption happens relative to upload. Telegram, as a
storage provider, never has the ability to decrypt anything it's holding.
