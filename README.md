# AIHackerHouse

AIHackerHouse is a local-only macOS SwiftUI prototype for visual knowledge capture.

## MVP Flow

1. Trigger capture with a three-finger trackpad double-tap.
2. The app captures the full display that contains the mouse pointer.
3. A lightweight remark field appears.
4. The compressed screenshot and remark are sent to Qwen `qwen3.6-plus` through DashScope's OpenAI-compatible endpoint.
5. The app displays a natural-language summary and structured note fields.
6. The compressed screenshot and analysis result are saved locally.
7. A floating desktop pet reflects capture, waiting, thinking, success, and error states.

## Local Configuration

Copy the example config and fill in your own DashScope API key:

```bash
cp .aihackerhouse.example.json .aihackerhouse.local.json
```

Then edit `.aihackerhouse.local.json`:

```json
{
  "dashScopeAPIKey": "your-api-key",
  "dashScopeBaseURL": "https://dashscope.aliyuncs.com/compatible-mode/v1",
  "qwenVisionModel": "qwen3.6-plus"
}
```

`.aihackerhouse.local.json` is ignored by Git.

## Running

Open `AIHackerHouse.xcodeproj` in Xcode and run the `AIHackerHouse` scheme.

You can trigger capture with:

- Three-finger double-tap on the trackpad.
- Double Option key as a debug fallback.

## macOS Permissions

The app may require these permissions in System Settings:

- Screen Recording for screenshot capture.
- Accessibility or Input Monitoring depending on local input behavior.

The project disables App Sandbox for the application target because this MVP is local-only and uses local config files plus private trackpad API experimentation.

## Local Data

Runtime data is stored under:

```text
~/Desktop/AIHackerHouse/AIHackerHouseData/
```

This directory contains compressed screenshots and `history.json`. History is append-only by default and does not impose an item count limit.
