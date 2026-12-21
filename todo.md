# TODO - GitHub Action release setup

Workflow: `.github/workflows/release.yml`. Runs on a pushed `v*` tag (created by
`c:\opt\projects\common\set-version.ps1`), or by hand from the Actions tab for an existing tag.

## Before the first release

- [ ] **Commit and push** the project changes (SDK-style csproj, leak/threading fixes, `.github/`, `installer/`).
- [ ] **Pick a version above both the app (4.5) and the newest tag (`v3.1`)**, e.g. 4.5.1:
      ```
      c:\opt\projects\common\set-version.ps1 4.5.1 "net48 SDK project, leak and threading fixes, release builds"
      ```
- [ ] **Watch the first run** in the Actions tab. Two parts were not tested locally:
  - The workflow has never run on GitHub.
  - The Inno Setup step (`installer\VStudioCleaner.iss`) has never been compiled (Inno Setup isn't installed here).
    The runner uses the preinstalled Inno Setup 6, or installs it with `choco install innosetup`.
- [ ] If a run fails after the tag is pushed: fix it, then re-run `set-version.ps1 4.5.1 "..." -force`,
      or start the workflow by hand with the tag name (it re-uploads assets with `--clobber`).

## MSIX signing (optional - the MSIX step is skipped until this is done)

Windows will not install an unsigned MSIX, so without these secrets the run only warns and skips it.

- [ ] Run once: `installer\new-msix-cert.ps1 -OutDir C:\keys` (creates a self-signed cert, `CN=LanDen Labs`).
- [ ] Add repo secrets (Settings > Secrets and variables > Actions):
  - `MSIX_CERT_PFX_BASE64` - base64 of `msix-signing.pfx` (the script copies it to the clipboard)
  - `MSIX_CERT_PASSWORD` - the PFX password
- [ ] Keep `msix-signing.pfx` out of git, and back it up. Keep using the same cert, or users have to re-trust it.
- [ ] With a self-signed cert, users must first import `msix-signing.cer` (attached to each release) into
      *Local Machine > Trusted People*. For a no-prompt install, swap in a commercial code-signing cert or
      Azure Trusted Signing; only the two secrets change.

## Release assets produced

| File | Runs on |
|---|---|
| `VStudioCleaner-X.Y.Z-portable.zip` | Windows 7 SP1 - 11 (needs .NET Framework 4.8) |
| `VStudioCleaner-X.Y.Z-setup.exe` | Windows 7 SP1 - 11; per-user install, warns if .NET 4.8 is missing |
| `VStudioCleaner-X.Y.Z.msix` + `msix-signing.cer` | Windows 10 1809+ / 11 (only when signing secrets are set) |
| `SHA256SUMS.txt` | checksums |

## Version flow (set-version.ps1)

- `set-version.ps1` updates:
  - `readme.md`: the `<!-- VERSION -->` / `<!-- DATE -->` markers
  - `VStudioCleaner.csproj`: `<Version>`
  - `VERSION` (created on the first run)

  Then it commits, tags and pushes.
- The app reads its version from `<Version>` (title bar, About dialog, file properties). The build date is
  stamped into the exe at build time.
- CI also passes `-p:Version=<tag>`, so the released binaries always match the tag. The workflow warns if
  the csproj `<Version>` is out of sync.
- README markers: keep each marker at the end of its line. set-version's regexes consume everything
  after `<!-- DATE -->` to end of line, and after `<!-- VERSION -->` up to the next space.

## Known limitations / follow-ups

- [ ] The MSIX sandboxes registry writes, so **Options > Register on Explorer menu** doesn't take effect
      in the MSIX install. It works in the setup.exe and zip versions.
- [ ] `VStudioCleaner\Resources\help.html` (shown in the app's ? dialog) still says "v2.5 (May 2013)" and links
      to the v2.5 source zip. set-version doesn't update HTML, so update it by hand or drop the version from the heading.
- [ ] `vstudiocleaner-key.pfx` (old strong-name key) is no longer used by the build; delete it if not needed elsewhere.
- [ ] Build locally with MSBuild / Visual Studio, not `dotnet build`. The `.resx` images need extra runtime DLLs
      when built for .NET Framework by the .NET Core MSBuild. For the same reason, `publish-csharp.ps1` (dotnet publish)
      doesn't suit this project as a pre-flight check; use `install.bat` or
      `msbuild VStudioCleaner\VStudioCleaner.csproj -restore -p:Configuration=Release`.
