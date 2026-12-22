<div align="center">

```
     _
  __| |___ _ __
 / _` / __| '_ \
| (_| \__ \ |_) |
 \__,_|___/ .__/
          |_|
```

### **D**angerously **S**kip **P**ermissions

**Two letters. Zero prompts. Every AI CLI.**

[![License: MITNC-1.0](https://img.shields.io/badge/license-MITNC--1.0-b86bff?style=flat-square)](LICENSE)
[![Windows](https://img.shields.io/badge/Windows-PowerShell%205.1%20%7C%207-4de1ff?style=flat-square&logo=windows&logoColor=white)](#-install)
[![macOS](https://img.shields.io/badge/macOS-bash%20%7C%20zsh-ff5fa2?style=flat-square&logo=apple&logoColor=white)](#-install)
[![Linux](https://img.shields.io/badge/Linux%20%7C%20WSL-bash%20%7C%20zsh%20%7C%20fish-ffd479?style=flat-square&logo=linux&logoColor=black)](#-install)
[![CLIs](https://img.shields.io/badge/AI%20CLIs-13-5af78e?style=flat-square)](#-the-shortcuts)

<img src="assets/demo.svg" alt="Typing cc, cx and ge launches Claude Code, Codex and Gemini with permission prompts off" width="760">

</div>

---

Every agentic CLI has a "stop asking me, just do it" mode, and every one spells it differently:

```text
claude  --dangerously-skip-permissions
codex   --dangerously-bypass-approvals-and-sandbox
gemini  --yolo
agy     --dangerously-skip-permissions
copilot --yolo
cursor-agent --force
opencode --auto
amp     --dangerously-allow-all
kiro-cli chat --trust-all-tools
...
```

**dsp** replaces all of that muscle memory with one rule: **two letters**.

```bash
cc          # Claude Code, permissions skipped
cx          # Codex, approvals + sandbox off
ge          # Gemini, YOLO mode
```

Extra arguments pass straight through, so `cc -c`, `cx exec "fix the tests"` and `ge -p "hi"` all work.

## ⚡ Install

The wizard detects which CLIs you already have, lets you pick the ones you want, and wires everything into your shell.

**Windows (PowerShell 5.1 or 7)**

```powershell
irm https://raw.githubusercontent.com/seanrobertwright/dsp/main/install.ps1 | iex
```

**macOS / Linux / WSL / Git Bash**

```bash
curl -fsSL https://raw.githubusercontent.com/seanrobertwright/dsp/main/install.sh | bash
```

Open a new terminal and type `cc`. That's it.

<details>
<summary><b>Prefer to read it first, or clone?</b></summary>

```bash
git clone https://github.com/seanrobertwright/dsp.git
cd dsp
./install.sh            # macOS / Linux / WSL / Git Bash
.\install.ps1           # Windows PowerShell
```

Both installers are plain, commented scripts with no dependencies. The only thing they do is write a few files under `~/.dsp` and add one clearly marked block to your shell profile.

</details>

<details>
<summary><b>Unattended / CI-friendly flags</b></summary>

| | bash / zsh / fish | PowerShell |
|---|---|---|
| Everything, no questions | `... \| bash -s -- --all --yes` | `& ([scriptblock]::Create((irm <url>))) -All -Yes` |
| Specific CLIs | `--select cc,cx,ge` | `-Select cc,cx,ge` |
| Preview only | `--dry-run` | `-DryRun` |
| Other shell(s) | `--shell zsh` / `--shell all` | n/a (wires both PowerShell editions) |

`--select` accepts designators (`cc`) or ids (`claude`).

</details>

## 🧙 The wizard

```text
     _
  __| |___ _ __
 / _` / __| '_ \
| (_| \__ \ |_) |
 \__,_|___/ .__/
          |_|
  dangerously skip permissions - two letters, zero prompts

  Pick the CLIs you want a shortcut for:

  > [x] cc  Claude Code          installed
    [x] cx  OpenAI Codex CLI     installed
    [x] ge  Gemini CLI           installed
    [ ] co  GitHub Copilot CLI   not found
    [x] cu  Cursor Agent         installed
    [x] oc  OpenCode             installed
    [ ] qw  Qwen Code            not found
    [ ] am  Amp                  not found
    ...

  claude --dangerously-skip-permissions
  up/down move   space toggle   a all   n none   i installed   enter confirm   q quit
```

- **Smart defaults:** CLIs it finds on your `PATH` are pre-selected; re-running remembers your last choices.
- **Collision warnings:** if a designator would shadow an existing command (`cc` is also the C compiler on Unix), the plan tells you before anything is written.
- **Customize:** answer `c` at the confirmation prompt to rename any shortcut.
- **Idempotent:** run it as often as you like; it replaces its own block, never duplicates it.

## 🎯 The shortcuts

| Keys | CLI | Expands to | Install the CLI |
|:---:|---|---|---|
| **`cc`** | [Claude Code](https://docs.claude.com/en/docs/claude-code) | `claude --dangerously-skip-permissions` | `npm i -g @anthropic-ai/claude-code` |
| **`cx`** | [OpenAI Codex CLI](https://github.com/openai/codex) | `codex --dangerously-bypass-approvals-and-sandbox` | `npm i -g @openai/codex` |
| **`ge`** | [Gemini CLI](https://github.com/google-gemini/gemini-cli) | `gemini --yolo` | `npm i -g @google/gemini-cli` |
| **`ag`** | [Antigravity CLI](https://antigravity.google) | `agy --dangerously-skip-permissions` | [antigravity.google](https://antigravity.google) |
| **`co`** | [GitHub Copilot CLI](https://github.com/github/copilot-cli) | `copilot --yolo` | `npm i -g @github/copilot` |
| **`cu`** | [Cursor Agent](https://cursor.com/cli) | `cursor-agent --force` | `curl https://cursor.com/install -fsS \| bash` |
| **`oc`** | [OpenCode](https://opencode.ai) | `opencode --auto` | `npm i -g opencode-ai` |
| **`qw`** | [Qwen Code](https://github.com/QwenLM/qwen-code) | `qwen --yolo` | `npm i -g @qwen-code/qwen-code` |
| **`am`** | [Amp](https://ampcode.com) | `amp --dangerously-allow-all` | `npm i -g @sourcegraph/amp` |
| **`ai`** | [Aider](https://aider.chat) | `aider --yes-always` | `python -m pip install aider-install && aider-install` |
| **`cr`** | [Crush](https://github.com/charmbracelet/crush) | `crush --yolo` | `npm i -g @charmland/crush` |
| **`ki`** | [Kimi Code CLI](https://github.com/MoonshotAI/kimi-cli) | `kimi --yolo` | `uv tool install kimi-cli` |
| **`kr`** | [Kiro CLI](https://kiro.dev/docs/cli) | `kiro-cli chat --trust-all-tools` | [kiro.dev/cli](https://kiro.dev/cli) |

> **Why these letters?** Mnemonic first, collision-avoidance second. `co` instead of `cp` (that's copy), `ge` instead of `gm` (that's `Get-Member` in PowerShell). `ag` is also the silver searcher; the wizard warns if you have it. Don't like one? Pick your own in the wizard.

<details>
<summary><b>Flag notes</b> (these tools change fast)</summary>

- **Verified against real installs:** Claude Code, Codex, Gemini, Antigravity, Copilot, Cursor Agent, OpenCode and Qwen Code were checked against their own `--help` output (Qwen by confirming it rejects unknown flags but accepts `--yolo`).
- **From official docs:** Crush (`--yolo`), Amp (`--dangerously-allow-all`) and Aider (`--yes-always`).
- **Kiro CLI** documents `--trust-all-tools` for 2.x; its 3.x line moves to structured permission files. If the shortcut stops working, edit the one line in [`registry/clis.tsv`](registry/clis.tsv).
- **Cursor Agent** `--force` allows commands unless explicitly denied; it is Cursor's closest equivalent.
- **OpenCode** `--auto` approves anything not explicitly denied in your config.

Flag changed upstream? Edit the registry and run `dsp update`, or send a PR.

</details>

## 🛠 Managing it

Once installed you also get a `dsp` command:

```text
dsp              show every shortcut and whether it's active / installed
dsp setup        re-run the wizard
dsp update       pull the latest scripts + registry, re-apply your choices
dsp uninstall    remove everything (shortcuts, profile hooks, ~/.dsp)
```

## 🔬 How it works

```text
install.sh / install.ps1
        │  reads
        ▼
registry/clis.tsv ─────────────┐   one line per CLI: id | keys | name | binary | flags | install | docs
        │                      │
        ▼                      ▼
~/.dsp/dsp.sh  (or dsp.ps1 / dsp.fish)       ~/.dsp/selected.tsv
   cc() { claude --dangerously-skip-permissions "$@"; }     (your choices + custom keys)
        ▲
        │ sourced by one marked block in .bashrc / .zshrc / $PROFILE / conf.d
```

- No daemon, no PATH edits, no binaries. Just shell functions generated from a text file.
- **bash/zsh** get functions (any stale alias of the same name is removed first). **fish** gets `function`s sourced from `conf.d`. **PowerShell** gets `function`s and removes conflicting aliases; both Windows PowerShell and PowerShell 7 profiles are wired.
- The profile block is fenced by `# >>> dsp >>>` / `# <<< dsp <<<`, so removal is exact and your own config is never touched.

### Add your own CLI

Append a line to [`registry/clis.tsv`](registry/clis.tsv):

```text
id|keys|Display Name|binary|flags|install hint|docs url
```

Run `dsp setup` and it shows up in the wizard. PRs adding new CLIs are very welcome.

## ☠️ Read this before you use it

These shortcuts do exactly what the name says: they launch an AI agent that can **run shell commands, edit and delete files, and make network calls without asking you first.** That is the point, and it's also the risk.

- Use them in repos you trust, ideally under version control with a clean working tree.
- Prefer a container, VM or dev box for anything touching production credentials or data you can't recover.
- Nothing here weakens the CLIs' *explicit deny* rules where they have them.
- You can always fall back to the normal command (`claude`, `codex`, ...) for the careful path. dsp never replaces those.

## 🧹 Uninstall

```bash
dsp uninstall
```

or, if the shortcuts are already gone from your shell: `~/.dsp/install.sh uninstall` (`& ~\.dsp\install.ps1 uninstall` on Windows).

## 🤝 Contributing

Issues and PRs welcome, especially for new CLIs and upstream flag changes. CI runs the installers on Linux, macOS and Windows against stub CLIs.

## 📄 License

Licensed under the [MIT + NO CLAUDE License (MITNC-1.0)](LICENSE): MIT-style terms for everyone except Anthropic, PBC; see [the-shop/mitnc](https://github.com/the-shop/mitnc).
