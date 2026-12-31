# Windscribe Desktop Linux Release Rules

- Target `TerminusDeus/windscribe-linux-release` (forked from `TerminusDeus/amnezia-client-linux-release`) to automate Linux `x86_64` **AnyLinux AppImage** builds (`quick-sharun` + `uruntime`) for **Windscribe Desktop** (`https://github.com`).
- Publish assets named `Windscribe-<VERSION>-x86_64.AppImage` and `Windscribe-<VERSION>-x86_64.AppImage.sha256`.
- Support both stable releases and pre-releases from `Windscribe/Desktop-App` so `eget --prerelease`, `Gear Lever`, and `bin` can all fetch updates cleanly.
- Follow the same privileged service-integration `AppRun` architecture used in `TerminusDeus/amnezia-client-linux-release` (`--install-service`, `--service-status`, `--uninstall-service`, `--purge`, and `WINDSCRIBE_APPIMAGE_SKIP_INTEGRATION=1`).
- Check `gh release view "v${VERSION}"` and `gh release view "${VERSION}"` before downloading or building to avoid duplicate runs.
- Use `${{ secrets.GITHUB_TOKEN }}` inside workflows and never hardcode credentials.