# About Buildify

## What is Buildify?

**Buildify** turns an Android phone into a local LLM HTTP server. It enables running open-weight quantized models (GGUF format) directly on the device and exposing them via OpenAI-compatible endpoints that other devices on the same Wi‑Fi can call.

## Core Features

- **GGUF Model Support**: Download and run open-weight models (1–4B parameter class) in GGUF format via llama.cpp
- **OpenAI‑Compatible API**: Endpoints `/v1/chat/completions` and `/completion` follow the OpenAI spec for tool compatibility
- **Cloudflare Tunnel**: Exposes the local server to the internet via a public HTTPS URL with zero configuration
- **Tailscale Mesh VPN**: Private access for devices on the same tailnet
- **API Key Protection**: Optional bearer token authentication to prevent unauthorized access on shared Wi‑Fi
- **Auto‑Stop Safeguards**: Configurable idle timeout, battery percentage threshold, and thermal protection
- **Two Hosting Modes**:
  - **Persistent** — projects stored in SQLite, survive reboots, auto‑restart
  - **Ephemeral** — sandboxed, auto‑wiped on stop, OS cache reclamation

## Architecture

```
Flutter UI (Dart) → MethodChannel → Kotlin foreground service → llama.cpp (llama-server)
                    → cloudflared tunnel → public HTTPS URL
```

- **UI**: Flutter with Riverpod state management (lib/main.dart)
- **Android Bridge**: Kotlin MethodChannel handlers (MainActivity.kt, AiServerService.kt)
- **Native Binaries**: `libllama-server.so` + companion `.so` files under `android/app/src/main/jniLibs/arm64-v8a/`
- **Model Storage**: App‑private directory `/data/data/<pkg>/files/models/`
- **Tunnel**: `cloudflared` binary shipped via jniLibs (`libcloudflared.so`)

## SDKs

Official client libraries are available:

| Language | Package |
|----------|---------|
| Python | `buildify-ai` (sdk/python/) |
| TypeScript/Node.js | `buildify-ai` (sdk/typescript/) |

Features include zero‑config LAN auto‑discovery, hardware telemetry, and transparent Gemini 2.0 Flash fallback.

## Port Allocation

- **8080**: Reserved for AI model inference (llama.cpp)
- **3000–3099**: Auto‑assigned to hosted backend projects
- **8787**: Router loopback port
- **8788**: Management API loopback port

## Development

- **Flutter SDK** ^3.7.0
- Run `flutter pub get`, `flutter analyze`, `flutter test`, `flutter run`
- See `CONTRIBUTING.md` for Git workflow and PR checklist

## License

MIT (see LICENSE file)

---

## UI/UX — Project Details Page

The **ProjectDetailPage** (`lib/pages/project_detail_page.dart`) provides a comprehensive details page for hosted projects with the following UI elements and features:

### Visual Design

- **Dark theme** with surface color `0xFF131312` consistent across the app
- **`GoogleFonts.spaceMono`** typography throughout all text elements
- **Radial gradient mesh background** effect on the details screen
- **Consistent card/container colors** (`0xFF1A1A1A`, `0xFF1F1F1E`, `0xFF1F1F1E`) with white accents and subtle borders (`Colors.white10`)

### Layout Structure

The page uses a `Scaffold` with a `GuidedTourOverlay` for onboarding, containing:

1. **Top Bar** — Includes back icon, "buildify" title, and project delete action (trash icon)

2. **Project Header** — Features:
   - Breadcrumbs navigation (`folder_open → project_name → subtype`)
   - Large bold project name typography
   - Runtime chips (e.g., `llama.cpp`, `on-device edge`)
   - Primary start/stop server button with status indicator (green when ONLINE, grey when OFFLINE)

3. **Metadata Grid** — Two-column or stacked layout showing:
   - Project ID (with copy button)
   - Repository/provider source
   - Live URL display (with open in browser and copy to clipboard actions)
   - Subdomain status (Live/Provisioning/Failed) with inline subdomain editing

4. **Security Section** — Bearer token authentication toggle:
   - Switch to require/remove API key
   - API key display with copy and regenerate actions
   - Explanation of `Authorization: Bearer <key>` header requirement

5. **System Status Section** — Console and server logs:
   - Searchable log filter field
   - Scrollable log list with color-coded entries (system/error/request)
   - Copy logs to clipboard button

6. **Project Actions** — Floating action style:
   - Start/Stop server toggle
   - Gateway tunnel start/stop/configure
   - Subdomain inline editing
   - Delete project confirmation dialog

### Features Preserved (all original functionality)

- **Live Control** — Start/stop the AI server with proper state management
- **Public Endpoint** — Displayed URL with copy to clipboard and browser launch
- **Gateway Tunnel** — Cloudflare tunnel setup using connector token, with retry and provisioning status
- **Configuration Metadata** — Provider/branch/port/local folder/build command/env vars display
- **API Security** — Bearer token requirement toggle and key management
- **System Logs** — Real-time logs with search filtering, log level color-coding, and copy functionality
- **Project Deletion** — Confirmation dialog before permanent deletion
- **Subdomain Editing** — Inline validation and update of the Cloudflare subdomain
- **Guided Tour** — Step-by-step onboarding using `GuidedTourOverlay` with consistent step patterns across the app

### UI Consistency with Other Pages

The Project Details page shares visual language with other screens in the application:

| Element | Consistency |
|---------|-------------|
| **Theme** | Dark `0xFF131312` throughout |
| **Typography** | `GoogleFonts.spaceMono` for all body/text |
| **Background** | Radial mesh gradient effect |
| **Guided Tour** | `GuidedTourOverlay` with identical step format |
| **Card/Pattern** | Consistent dark cards with white borders |
| **Iconography** | Same icon set and styling |
| **Interactions** | Same ripple/feedback patterns |
| **Status Indicators** | Color-coded badges (green ONLINE, grey OFFLINE, orange FAILED) |

The page maintains all original project-hosting features while using the same visual design system as the rest of the application, ensuring users familiar with other parts of Buildify (such as the AI model detail pages) will recognize the patterns immediately.