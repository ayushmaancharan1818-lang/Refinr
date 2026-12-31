# Refinr: improve your AI prompts in place, in almost any Mac app

**Select a rough prompt, click once, and paste back a clearer one.** Refinr is a free, open source Mac app. It works with your own API key for Claude, OpenAI, Google Gemini or OpenRouter, or with the Claude Code already on your Mac.

[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE) ![macOS 13 or later](https://img.shields.io/badge/macOS-13%2B-black?logo=apple) ![Apple silicon and Intel](https://img.shields.io/badge/Mac-Apple%20silicon%20%2B%20Intel-2F5FC7) ![Built with SwiftUI](https://img.shields.io/badge/Swift-SwiftUI-orange?logo=swift)

[Download](../../releases/latest) · [Install](#install) · [Choose your AI](#choose-your-ai) · [What leaves your Mac](#what-leaves-your-mac) · [FAQ](#faq)

![Refinr](docs/banner.png)

Write your prompt wherever you already work. Select it with the mouse, click **Enhance Prompt** beside the cursor, read the new version, then **Paste** it over your text or **Cancel**.

- **Stays where you are:** no new window to copy into, and your text stays selected while you decide.
- **Keeps your meaning:** the AI is told to keep your intent and language, and not to answer the prompt or make things up.
- **Nothing changes without you:** your text is only replaced when you click Paste.
- **Your choice of AI:** four kinds of API key, or Claude Code. With OpenRouter you can search every model it offers, including open-source ones.
- **Private by design:** no Refinr account, server, analytics or logs.

> **Early version.** Refinr is a small pilot project. AI can still add details you didn't ask for, so read the new prompt before you paste it.

## What you need
- macOS 13 or later, on Apple silicon or Intel
- One AI from the [table below](#choose-your-ai)

## Install
1. Download the `.dmg` from the [latest release](../../releases/latest) and open it.
2. Drag **Refinr** onto the **Applications** folder beside it, then open Refinr from Applications.
3. macOS will say it can't check the app, because Refinr isn't notarized by Apple. Click **Done**.
4. Open **System Settings → Privacy & Security**, scroll down to the message about Refinr and click **Open Anyway**. Confirm with your password. You do this once per download.
5. In the Refinr window, click **Allow Access**, then turn on **Refinr** under **Privacy & Security → Accessibility**. Refinr needs this to read the text you select and paste the new prompt.

If the permission seems stuck, remove Refinr from the Accessibility list with the minus button and add it again. Prefer not to run a downloaded app? [Build it yourself](#build-it-yourself).

## Choose your AI
Click Refinr in the Dock, then pick a provider and a model.

| Choice | What you need | Cost | State |
|---|---|---|---|
| Claude | An [Anthropic API key](https://platform.claude.com/settings/keys) | Anthropic bills you | Beta, tested |
| OpenAI | An [OpenAI API key](https://platform.openai.com/api-keys) | OpenAI bills you | Beta, tested |
| Google Gemini | A [Gemini API key](https://aistudio.google.com/apikey) | Free tier, or Google bills you | Beta, tested with Gemini 3.5 Flash-Lite |
| OpenRouter | An [OpenRouter key](https://openrouter.ai/settings/keys) | OpenRouter bills you. Some models are free | Beta, tested with Claude Haiku 5.5 and GLM-5.3 (free) |
| Claude Code | [Claude Code](https://code.claude.com/docs) installed and signed in | Counts toward the account it's signed in to | Beta, tested |

- API keys are saved in your Mac's Keychain.
- **Which OpenRouter model?** Start with `anthropic/claude-haiku-5.5`. It's quick and costs very little per prompt. `z-ai/glm-5.3:free` also works, but it's slower.
- **Free OpenRouter models** have daily limits and are sometimes too busy to reply. Some may train on what you send, so don't use them for anything private.
- **Which Gemini model?** Use Gemini 3.5 Flash-Lite, which is already selected for new users. In our tests, Gemini 3.8 Flash stalled and didn't return a rewrite.
- **Gemini in Europe:** Google's terms require apps offered to people in the EEA, UK or Switzerland to use its paid service. If you're there, use a key from a project with billing turned on.

### About Claude Code
Refinr runs the Claude Code on your Mac, unmodified. You sign in only inside Claude Code, and Refinr never reads its credentials. All of its tools are turned off and file mentions are blocked, so the text you select can't run commands or read files.

Anthropic's [terms](https://code.claude.com/docs/en/legal-and-compliance) restrict how other apps may use Claude plan sign-ins, and don't clearly cover this case. To be safe, sign in to Claude Code with an API account, or use the Claude API key option.

## Use it
<img src="docs/popup.png" width="380" alt="The Refinr popup showing a rewritten prompt with Cancel and Paste buttons">

- **Mouse:** select text and click **Enhance Prompt**.
- **Keyboard:** press **Control+Option+E**. Use this in apps where the button doesn't appear.
- **Close:** press Esc or click anywhere else. Your text stays as it was.
- **Changed your mind?** If your selection changes while the popup is open, Refinr offers **Copy** instead of **Paste**, so nothing is overwritten by mistake.
- **Pause:** click the wand in the menu bar and choose **Pause**. Closing the window doesn't quit Refinr. **Quit Refinr** is in the same menu.

## What leaves your Mac
**Your text goes only to the AI you chose, and only after you click Enhance Prompt or press the shortcut.**

| Choice | Where your text goes |
|---|---|
| Claude | Anthropic |
| OpenAI | OpenAI. Refinr asks it not to store the reply |
| Google Gemini | Google. **On the free tier, Google may use your text to improve its products, and people may review it** |
| OpenRouter | OpenRouter, and the company running the model you pick |
| Claude Code | Anthropic. Claude Code adds its own note, which can include your account's email address |

Each provider's own privacy terms apply too, and some keep data for a time. Claude Opus 5.6, for example, needs 30-day retention.

**What stays on your Mac:**
- When you select text with the mouse, Refinr reads it to decide whether to show the button. It goes nowhere unless you click.
- Password fields that macOS marks as secure are skipped. A password shown as ordinary text can't be recognised.
- The clipboard is used only to paste, and to copy when you use the shortcut in an app that doesn't share its selection. Your previous clipboard contents are put back afterwards.

## What it cannot do
- Show the button in every app. Some don't share their selected text, so use the shortcut there.
- Replace text you can't edit, such as an article on a web page.
- Tell when nothing is selected in some code editors, which copy the whole line when you use the shortcut.
- Avoid VoiceOver's keys. VoiceOver also uses Control+Option, so the shortcut can clash with it.

## FAQ
**Is it free?** Yes, Refinr is free and open source. Your AI provider may charge you for what you use.

**Do I need an API key?** Not if you use Claude Code. The other options each need their own key.

**Why does it need the Accessibility permission?** It's how a Mac app reads the text selected in another app and pastes into it.

**Why did my short prompt barely change?** Refinr tells the AI not to invent requirements. The more you write, the more it has to work with.

**Why does macOS warn me about it?** Refinr isn't notarized, which needs a paid Apple developer account. You can read the code and build it yourself instead.

**Can other apps use Control+Option+E?** Only after you quit Refinr. Pausing it keeps the shortcut reserved.

**How do I remove it?** Remove your API keys in the Refinr window, quit it, then delete the app.

## Build it yourself
You need Xcode.

```bash
./scripts/setup-signing.sh
./scripts/run.sh
```

The first command creates a free signing certificate in your keychain, and you only run it once. The second builds Refinr, installs it to `~/Applications` and opens it.

macOS ties the Accessibility permission to an app's signature. Signing every build with the same certificate is what stops the permission resetting, so always build with these scripts and keep the certificate.

- **Tests:** run `swift test`. Adding `REFINR_LIVE=1` in front also contacts the real providers with a fake key, and uses a little of your Claude Code allowance.
- **Release:** set the version in `Resources/Info.plist`, then run `./scripts/release.sh` to make the `.dmg`. Sign every release with the same certificate, or people will have to grant the permission again.
- **Code:** each AI provider has its own file in [Sources/Refinr/Providers](Sources/Refinr/Providers).

## License
MIT. See [LICENSE](LICENSE).

Refinr is an independent project, not made or endorsed by Apple or any of the AI companies above.
