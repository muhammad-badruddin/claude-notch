# AgentMonitor

A small macOS menu bar app that shows your Claude Code usage in the notch: hover to see 5-hour and weekly rate-limit percentage left, reset times, active sessions, and tokens used today. Everything runs locally.

Inspired by [AgentNotch](https://www.agentnotch.app/).

<p align="center">
  <img src="docs/screenshot.png" width="500" alt="AgentMonitor expanded on hover">
</p>

<p align="center">
  <video src="docs/demo.mov" controls width="500"></video>
</p>


## How it works

- **Usage %/reset times** — read from Anthropic's `/api/oauth/usage` endpoint (the same one `claude` itself uses for `/usage`). This is an **undocumented, unofficial endpoint** — it could change or break without notice. Your OAuth token is read from the macOS Keychain at runtime (the same place the `claude` CLI stores it) and never touches disk or leaves your machine except in that one HTTPS request to `api.anthropic.com`.
- **Active sessions / tokens today** — computed locally by scanning `~/.claude/projects/*/*.jsonl` transcript files. Nothing is uploaded.

## Build & run

Requires Xcode 15+ / macOS 14+.

```sh
swift build                  # debug build, or:
Scripts/make-app.sh          # release build, packaged as AgentMonitor.app
open AgentMonitor.app
```

To run at every login, add `AgentMonitor.app` under **System Settings → General → Login Items & Extensions**.

### Keychain access

On first launch (and after every rebuild, since ad-hoc code signing changes the binary's signature each time) macOS will prompt to allow AgentMonitor to read the `Claude Code-credentials` keychain item. Click **Always Allow**.

## Scope

Claude Code only — no Cursor/Codex support, no "needs you" attention detection, no settings UI, no auto-updater. PRs welcome.

## License

MIT — see [LICENSE](LICENSE).
