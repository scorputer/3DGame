# LUCA: Genesis to Cosmos — Autonomous Closed-Loop QA Rules

You are working on a Godot 4.7.2-stable 3D evolutionary simulation (`scorputer/3DGame`).

## Mandatory Closed-Loop Workflow
1. **Never ask the user to test or verify your work.** You have direct shell access to Godot 4.7.2 and Python.
2. After every code, shader, or `.tscn` edit, run:
   ```powershell
   powershell -ExecutionPolicy Bypass -File tools/verify_all.ps1
   ```
3. If ANY step fails (static validation, import error, GDScript compilation error, unit/smoke test failure, or visual pixel-diff failure), read the exact stack trace, fix the root cause, and re-run `tools/verify_all.ps1`.
4. **Visual Inspection Gate:** After `tools/verify_all.ps1` exits `0`, inspect the rendered PNGs in:
   `%APPDATA%\Godot\app_userdata\LUCA: Genesis to Cosmos\qa_screenshots\creator_matrix\`
   Check every image for:
   - Organic, believable silhouettes (no floating/clipping parts, no raw primitive placeholders).
   - Visible PBR normal-map surface relief and lighting contrast (no flat plastic shading).
   - Clean UI layout at `1280x720` with zero truncated text or clipped buttons.
5. If any visual defect exists, iterate on the shader, mesh generator, or `.tscn` layout and re-run the full loop until the rendered output meets release quality.
6. Only report back to the user once `tools/verify_all.ps1` passes with `0` errors AND the rendered screenshots pass visual inspection.
