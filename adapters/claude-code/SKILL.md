# /design Skill for Claude Code

A Claude Code skill that provides zero-friction access to Open Design with automatic service health checking, contextual prompt guidance, and intelligent error handling.

## Configuration

- **name:** design
- **description:** Open Design—local-first AI design tool. Detects installed design systems (Linear, Vercel, Notion, Ant Design, Tailwind), auto-starts service if needed, opens browser, and provides starter prompts.
- **triggers:** 
  - `/design` - Open design tool immediately
  - `/design <description>` - Open with contextual prompt suggestions (e.g., `/design dashboard`, `/design mobile app`)
  - `/design-landing` - Template-specific: landing page design
  - `/design-mobile` - Template-specific: mobile app UI
  - `/design-dashboard` - Template-specific: dashboard UI

## Execution Flow

### 1. Health Check (2 second timeout)

```bash
curl -s http://localhost:7457/api/health --max-time 2
```

**Success (HTTP 200):** Proceed directly to step 3.

**Failure/Timeout:** Proceed to step 2.

### 2. Service Startup (15 second timeout)

If health check fails:

```bash
launchctl start com.open-design.app
sleep 2

# Wait up to 15 seconds for service to become healthy
for i in {1..15}; do
  if curl -s http://localhost:7457/api/health --max-time 1 > /dev/null 2>&1; then
    echo "Service started (${i}s)"
    break
  fi
  [ $i -lt 15 ] && sleep 1
done
```

**Success:** Proceed to step 3.

**Timeout (no 200 response after 15s):** Show error and fallback instructions (see step 4).

### 3. Open Browser

```bash
open http://localhost:7457
```

Automatically opens Open Design web UI in the default browser.

### 4. Contextual Prompt Guidance

After opening browser, analyze the user's input and print:

```
🎨 Design Skill Activated

Suggested Starter Prompt:
────────────────────────────────────────
Copy and paste this into Open Design:

"Create a [component type] for a [description]
Design System: [detected or recommended]
Layout: [responsive/mobile/desktop]"
────────────────────────────────────────

Detected Design Systems:
• Vercel AI SDK (if ai package found)
• Linear Design (if Linear workspace configured)
• Tailwind CSS (if tailwind config found)

Recommended Templates:
• Dashboard (for data visualization)
• Mobile App (for iOS/Android UX)
• Landing Page (for marketing)
```

### 5. Fallback: Service Startup Failed

If service doesn't start within 15 seconds, show:

```
⚠️ Service Startup Failed

The Open Design service failed to start. Here are your options:

Option 1: Manual Startup
Run this in your terminal:
  cd /path/to/open-design
  pnpm tools-dev start web

Option 2: Check Installation
Verify installation with:
  bash scripts/install.sh

Option 3: Debug Service
Check the service logs:
  tail -50 ~/Library/Logs/open-design.log

Or try to start manually:
  launchctl start com.open-design.app
  sleep 3
  curl http://localhost:7457/api/health

Troubleshooting:
- Port conflict? Use: lsof -ti:7456 or lsof -ti:7457
- Service not registered? Run: bash scripts/install.sh
```

## Prompt Engineering

### Smart Prompt Suggestion Algorithm

1. **Detect keywords** from user input:
   - Component type: "button", "modal", "card", "form", "dashboard", "landing", "mobile", etc.
   - Context: "dark mode", "accessible", "animated", "responsive", "animated", etc.
   - Design system: "linear", "vercel", "tailwind", "ant design", "chakra", etc.

2. **Map to templates:**
   - If "dashboard" → suggest Dashboard template + data viz layout
   - If "mobile" → suggest Mobile App template + touch-friendly layout
   - If "landing" → suggest Landing template + hero section
   - Default → suggest matching component type

3. **Select design system:**
   - Check for detected systems in project
   - Match keywords in user input
   - Fallback: "Linear" (most common)

4. **Generate prompt:**
   ```
   Create a [component] for [context]
   Design System: [detected]
   Requirements: [user-specified or defaults]
   ```

### Example Mappings

| User Input | Template | Design System | Prompt |
|------------|----------|---------------|--------|
| `/design dashboard` | Dashboard | Linear | "Create a dashboard with real-time metrics. Design System: Linear. Include: sidebar, charts, KPIs" |
| `/design mobile checkout` | Mobile App | Tailwind | "Design a mobile checkout flow. Design System: Tailwind. Include: product, payment, confirmation" |
| `/design landing page` | Landing | Vercel | "Create a modern landing page. Design System: Vercel AI. Include: hero, features, CTA, footer" |
| `/design dark theme button` | Component | Linear | "Create an accessible button with dark theme. Design System: Linear. States: default, hover, active, disabled" |

## Skill Code Structure

```javascript
// pseudocode structure
async function designSkill(userInput) {
  // 1. Health check
  const isHealthy = await healthCheck(7457);
  
  if (!isHealthy) {
    // 2. Start service
    await startService();
    const started = await waitForService(15000);
    
    if (!started) {
      // 5. Show fallback
      showStartupFailedError();
      return;
    }
  }
  
  // 3. Open browser
  await openBrowser('http://localhost:7457');
  
  // 4. Show prompt guidance
  const suggestion = generatePromptSuggestion(userInput);
  printPromptGuidance(suggestion);
}
```

## Error Handling

| Error | Cause | Action |
|-------|-------|--------|
| Health check times out | Service not running | Try to start with launchctl |
| Service fails to start | Port conflict / installation issue | Show port diagnostics + reinstall instructions |
| Browser won't open | macOS permissions | Manual URL: http://localhost:7457 |
| pnpm command not found | Environment issue | Guide to nvm setup or pnpm install |

## Non-Goals

- No AI-driven design (all intelligence in Open Design UI)
- No CLI-based design output
- No local file generation or export
- No design system auto-detection via code analysis (detection is informational only)

## Maintenance

- **Update triggers:** When new design templates are added to Open Design
- **Update health endpoint:** If API structure changes
- **Port configuration:** Currently hardcoded to 7457; could be parameterized
