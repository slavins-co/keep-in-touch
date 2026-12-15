# compose-app-icon (vendored)

- **Source:** https://github.com/giginet/apple-icon-composer-skill, commit `43b96bf` (2026-10-01), plugin version 2.0.1, folder `plugins/icon-composer/skills/compose-app-icon`.
- **License:** Apache-2.0, in `LICENSE` here.
- **Changed from upstream:** `scripts/tests/` removed, because the tests read fixtures that live outside the skill folder. Nothing else changed.
- **Vetted 2026-12-14:** every file read before install. The scripts use only the standard library and `jsonschema`; `uv.lock` resolves from PyPI only. No network calls, no subprocesses.
- **Known schema gap (Xcode 27.2, Icon Composer 27.2):** `icon-schema.json` accepts `supported-platforms.squares` only as `"shared"` and requires `squares`. Apple's own Icon Composer templates in Xcode write `"squares": ["iOS"]` (and `["macOS"]`) and a watchOS-only `{"circles": ["watchOS"]}`; all three fail validation, though `ictool` renders them. Inbound's `AppIcon.icon` uses `"shared"` and validates. Treat a `supported-platforms` error as a schema gap, not a broken icon, and confirm with `ictool`.
- **Running it here:** `uv` is at `~/.local/bin/uv`. From `scripts/`: `uv sync --no-dev`, then `uv run python validate_icon.py ../../../../ios/PackageTracker/AppIcon.icon`.
