# opencode-session-cli

`ocs` sends messages between OpenCode sessions by wrapping `opencode api`. Single-file Node script, no dependencies.

Run `ocs --help` for the full command reference; the help text is the source of truth for usage.

## Install

```sh
ln -sf "$PWD/ocs" /opt/homebrew/bin/ocs
```

Requires `node` and the `opencode` CLI (developed against v2.5.1) with its background service running.

## Behavior notes

- Endpoints used: `POST /api/session/{id}/prompt`, `POST /api/session/{id}/synthetic`, `GET /api/session`, `GET /api/session/{id}/message`, `GET /api/session/{id}/inbox`, `POST /api/experimental/session/{id}/wait`.
- `opencode api` does not substitute `{sessionID}` in paths and ignores `--param` for query parameters. `ocs` builds the final URL itself.
- `wait` is an experimental endpoint and may change without notice.
- `--wait` waits for idle, then checks the item left the inbox, then prints the last assistant text after the item. Exit code 3 means the item was never delivered (for example, the target has a staged revert).
- Sender header: `send` creates a `user` item, which the receiving model treats as user input. `ocs` therefore prefixes every message with a plain-text header saying it comes from another session and was not approved by the user, and stores `metadata {via, from}` (not shown to the model). `--no-from` drops only the header.
- Message list shapes: delivered user/synthetic messages carry top-level `text`; the POST response and inbox items use `payload.text`.

## Test

`./smoke-test.sh` creates a throwaway session in a temp directory, exercises send, notify, read, inbox, wait, argument errors, and the staged-revert case, then deletes the session. It sends messages only to that session and calls the model a few times.
