# Publishing xtermium to package managers

Two repositories hold all of this:

- `homebrew-tap/` becomes **xtermium/homebrew-tap** (Homebrew finds `brew tap xtermium/tap` only under that name).
- Everything else here (`aur/`, `choco/`, `winget/`, `.github/workflows/`, this file) becomes **xtermium/packages**. Its three workflows poll GitHub every hour, as the Scoop bucket's Excavator does, so the app repository needs no change and holds none of these tokens.

Every workflow takes the new version from the GitHub API (`releases/latest`, or the `nightly` release's name: `xtermium nightly 2026-11-10 03:53:28 UTC` becomes `20261110.035328`, as in Scoop) and the sha256 from the digest GitHub records for each uploaded file, so nothing is downloaded to bump.

| Manager | Stable | Nightly | How it stays current | Verified how |
|---|---|---|---|---|
| Homebrew (macOS) | `xtermium` cask, universal .dmg | `xtermium@nightly` cask, rolling .dmg, stamped version + real sha256 | homebrew-tap `bump.yml`, hourly, commits with `GITHUB_TOKEN` | `ruby -c`, `brew style` (no offenses), `brew livecheck` (both current); `brew audit` on Linux checks no cask rules, so not really audited; never installed on a Mac |
| AUR (Arch) | `xtermium-bin`, repackaged .deb | `xtermium-nightly-bin`, same, stamped version + real sha256 | packages `aur.yml`, hourly: bumps, commits, pushes to the AUR over SSH | built with `makepkg -s`, installed with `pacman -U`, `namcap`, `xtermium help` in `archlinux:latest`; conflict both ways checked |
| winget (Windows) | `Xtermium.Xtermium`, MSI, machine scope | none (see below) | packages `winget.yml`, hourly, says when a release is due; `winget/submit.py` opens the pull request to microsoft/winget-pkgs | `winget validate` succeeded; not installed |
| Chocolatey (Windows) | `xtermium`, downloads the MSI with its checksum | none (see below) | packages `choco.yml`, hourly: packs and pushes each release | `choco pack` in `chocolatey/choco`; not installed |
| Scoop (exists) | `xtermium` | `xtermium-nightly` | Excavator, hourly | in use |
| apt and dnf (Debian, Ubuntu, Fedora, openSUSE…) | `xtermium`, the release's .deb and .rpm as they are | `xtermium-nightly`, the nightly's renamed and versioned per build | packages `repo.yml`, hourly: adds the new build to https://packages.xtermium.com (R2), signs, uploads, keeps the newest 3 of each | `repo/try.sh` installs, swaps to the nightly and back, runs `xtermium help`, in Debian, Ubuntu 24.04, Fedora and Tumbleweed containers, locally against a test key and after every publish |
| Flatpak (any Linux) | `com.xtermium.XTermium` branch `stable`, the release's .deb repackaged | branch `nightly`, the nightly's .deb | packages `repo.yml`, hourly: adds the new build to https://packages.xtermium.com/flatpak (R2, `flatpak/` prefix), signs, uploads, keeps the newest 3 commits of each branch; only for builds that know the Flatpak (see below) | `repo/flatpak.sh` built both branches in a privileged Debian container (throwaway key, the real nightly and release .deb, check overridden), a later run added a commit, pruned to the newest 2 (`KEEP=2`) and skipped the branch already published; a clean container installed from the `.flatpakref` (Flathub came with it), updated, ran `help`; the upload ran against a local S3 (moto), and a deb/rpm publish after it left `flatpak/` alone; `repo/flatpak-try.sh` repeats the install after every publish; the tray's `libayatana-appindicator`, a bundled tray and the permissions were never run with a desktop session |

## Homebrew: once

1. Create the public repository **xtermium/homebrew-tap**; push `homebrew-tap/` as its root.
2. Settings › Actions › General › Workflow permissions: **Read and write**. No secrets: `bump.yml` uses `GITHUB_TOKEN`.
3. Try it on a Mac: `brew tap xtermium/tap && brew install --cask xtermium`, then `brew audit --cask --strict --online xtermium/tap/xtermium xtermium/tap/xtermium@nightly` (the audit only works on macOS).

Then: a release or nightly build reaches the casks within the hour. The .dmg is signed with a Developer ID and notarized (since v0.10.0), so Gatekeeper opens a cask install with no extra step. Submitting to homebrew/cask itself instead of a tap needs a signed app (it disables casks that fail Gatekeeper since September 2026), which it now is, and some popularity; not needed for the tap.

## AUR: once

1. Create an AUR account (aur.archlinux.org › Register) for the project, e.g. `xtermium`, with a project address.
2. Make a key pair just for this: `ssh-keygen -t ed25519 -N '' -C xtermium-aur -f aur_key`. Paste `aur_key.pub` into the AUR account (My Account › SSH Public Key).
3. Create the public repository **xtermium/packages**; push this folder (without `homebrew-tap/`). Settings › Actions › General › Workflow permissions: **Read and write**.
4. Secret **`AUR_SSH_PRIVATE_KEY`** in xtermium/packages: the contents of `aur_key`. Then delete the local copy.
5. Actions › aur › Run workflow. The first run creates both AUR packages (pushing to a new name creates it) and logs `pushed xtermium-bin`, `pushed xtermium-nightly-bin`.

Then: hourly, `aur/bump.sh` sets `pkgver` and `sha256sums`, regenerates `.SRCINFO`, commits here, and pushes to the AUR whatever differs from it. `yay -S xtermium-bin` or `yay -S xtermium-nightly-bin`; the two replace each other (`provides`/`conflicts` = `xtermium`). The `Maintainer:` line says `xtermium <support@xtermium.com>`.

Plain `git` over SSH is used instead of an action such as KSXGitHub/github-actions-deploy-aur: it is a dozen lines, needs no third-party code with the key, and the AUR host key is pinned in the workflow (checked against the fingerprint on aur.archlinux.org).

## winget: once

1. The first version goes in by hand, from a fork of microsoft/winget-pkgs: copy `winget/manifests/x/Xtermium/Xtermium/0.9.0/` to the same path in the fork, then open a pull request titled `New package: Xtermium.Xtermium version 0.9.0` (and sign Microsoft's CLA when the bot asks). Or `wingetcreate submit winget/manifests/x/Xtermium/Xtermium/0.9.0 --token <token>`.
2. Expect a moderator question: the installers are not Authenticode-signed, and new packages from an unsigned publisher get a manual look (SmartScreen/Defender scans run on every PR).
3. The account that opens a pull request must have signed Microsoft's Contributor License Agreement: `xtonousou` has.

Then: within the hour of each release, `winget.yml` checks that winget-pkgs has neither the version nor an open pull request for it, and opens an issue here. `python winget/submit.py` on a Windows PC, signed in to GitHub with `gh`, makes the manifest with `wingetcreate update` (pinned v1.12.13.0, which reads the new MSI's hash and ProductCode and gets no token), checks it and opens the pull request; `try` after it stops before that. Microsoft's moderators merge it, usually within a day or two.

Why MSI and not the setup .exe: the MSI installs for all users, has a fixed UpgradeCode (`{80E46DA4-1156-5387-8E28-C10888864271}`) that ties every version together in winget's upgrade matching, and is what Scoop and Chocolatey use, so all three install the same files. The ProductCode changes with every build, so the manifest lists it only per installer, where wingetcreate refreshes it.

### Nightly on winget: not offered

winget-pkgs policy asks for "unique URLs per version of a package to avoid the hash-mismatch errors" (doc/Policies.md, "Manifest URLs"); the nightly's URL is the same every night and its file changes, so any nightly manifest is wrong from the next build until a new pull request merges. Neovim does ship `Neovim.Neovim.Nightly` that way, and the winget bot rewrites its hash every few days; between rewrites it fails to install. With a version per build there would be a pull request a night, each needing moderation, and every earlier one left pointing at a file that no longer matches. The nightly MSI also carries the last release's version and shares the release's UpgradeCode, so winget would see the release and the nightly as the same installed app. A private winget REST source would work but is far more than a nightly needs. Windows users who want nightly builds use Scoop's `xtermium-nightly`.

## Chocolatey: once

1. Create an account on community.chocolatey.org (for the project), copy its API key (Account › API Keys). Secret **`CHOCO_API_KEY`** in xtermium/packages.
2. Actions › choco › Run workflow pushes nothing while the package is at the latest release. For the first submission push 0.9.0 by hand from Windows: `cd choco\xtermium; choco pack; choco push xtermium.0.9.0.nupkg --source https://push.chocolatey.org/ --api-key <key>`, or set the nuspec version back to 0.8.0 and let the workflow push 0.9.0.
3. Answer the moderators on the package page. Every version of a new package is reviewed by a person (automated validation and a test install run first); expect questions about the unsigned MSI.
4. When a moderator asks for a change ("Waiting for Maintainer"), fix `choco/xtermium`, commit, and run Actions › choco › Run workflow with **resubmit** ticked: the same version is packed and pushed again, which is what they ask for. Until one version is approved Chocolatey refuses any newer one with a 403, so `choco.yml` waits (a notice, not a failed run) while the public feed lists no approved version, and pushes the latest release by itself in the hour after the approval. Asked on 2026-11-11 for 0.9.0: the icon from a CDN (`cdn.jsdelivr.net/gh/xtermium/xtermium@v<version>/icons/128x128.png`, not raw.githubusercontent.com) and a `<copyright>` line; the title also says more than the id now.

Then: within the hour of each release, `choco.yml` points the package at the new MSI with GitHub's digest, packs, pushes, and commits the change. A failed push commits nothing and is retried next hour. The package has no uninstall script: Chocolatey's automatic uninstaller removes the MSI by its Programs and Features entry.

### Nightly on Chocolatey: not offered

Chocolatey wants a pre-release as a version of the same package, not a package of its own: `xtermium-nightly` breaks rule CPMR0024 ("Prerelease information shouldn't be included as part of Package Id"), and the package guide says the beta and the release "have the SAME package id, just different versions". So a nightly would be `xtermium 0.9.1-nightly202611100353`, installed with `--pre`. But every version of a community package is moderated by a person unless the package is trusted, the test install happens after the push, and the nightly's file changes at the same URL each night, so its checksum is often wrong before a moderator gets to it; embedding the MSI instead means a 21 MB binary through moderation each night. Revisit once the package has trusted status (vendor packages with a clean history can get it, and then skip human review): then a weekly pre-release with the MSI embedded would be reasonable. Until then, Scoop's `xtermium-nightly`.

## apt and dnf repository: once

One repository for both systems, `https://packages.xtermium.com`: an R2 bucket (`xtermium-packages`) behind a custom domain on the xtermium.com zone. `deb/` is a flat apt repository, `rpm/` a dnf one (zypper reads it too), and beside them `xtermium.asc` (the key), `xtermium.sources` and `xtermium.repo`, which the instructions put in place. The app recognises an install from it by those two files and gives the system's own upgrade command (app `src/updater.rs`).

1. A GPG key only for this, made offline: `gpg --quick-generate-key "xtermium packages <packages@xtermium.com>" rsa4096 sign never` (RSA so old systems read it; no expiry, because an expired repository key breaks every install until each fetches a new one). Its public half is `repo/xtermium.asc`, fingerprint `FFF7 7619 E13F CF89 CE73  D163 A4D5 033C 183A 8F39`; `repo/gpg.sh` refuses any other. Secrets **`REPO_GPG_KEY`** (`gpg --armor --export-secret-keys`) and **`REPO_GPG_PASSPHRASE`**. Keep the key folder (it has the revocation certificate) offline. Mail to packages@xtermium.com is forwarded to the owner (Cloudflare Email Routing).
2. R2 › Manage API tokens: "Object Read & Write" on `xtermium-packages` only. Secrets **`R2_ACCESS_KEY_ID`** and **`R2_SECRET_ACCESS_KEY`**; variable **`R2_ENDPOINT`** (`https://<account id>.r2.cloudflarestorage.com`).
3. Actions › repo › Run workflow.

Then: within the hour of a release or a nightly build, `repo.yml` fetches the four files (each checked against GitHub's digest), builds both repositories in Debian and Fedora containers, uploads new packages before the indexes that name them and deletes the old ones after, commits `repo/published`, and installs from the live repository on four systems. Indexes are sent with `Cache-Control: no-cache`, packages (a name per version) as immutable. The newest 3 versions of each package stay (`repo/kept.sh`): each run downloads what the repository holds (its `files.txt`), adds the new build and drops the oldest, so `apt install xtermium-nightly=<version>` or `dnf install xtermium-nightly-<version>` can go back two builds. A package already published is never made or signed again, so a file never changes under its name.

The nightly's .deb and .rpm are named `xtermium` with the last release's version, like the release's. Here they become `xtermium-nightly` (as on the AUR and in Scoop), version `<release>+nightly.<build time>` (.deb) or release `<build time>` (.rpm), conflicting with `xtermium`, so the two sit in one repository and each night's build is an upgrade. A .deb or .rpm downloaded from GitHub adds no repository; the instructions do.

Install, as the wiki says:

```sh
# Debian, Ubuntu
sudo curl -fsSLo /usr/share/keyrings/xtermium.asc https://packages.xtermium.com/xtermium.asc
sudo curl -fsSLo /etc/apt/sources.list.d/xtermium.sources https://packages.xtermium.com/xtermium.sources
sudo apt update && sudo apt install xtermium          # or xtermium-nightly
# Fedora, RHEL
sudo curl -fsSLo /etc/yum.repos.d/xtermium.repo https://packages.xtermium.com/xtermium.repo
sudo dnf install xtermium                             # or xtermium-nightly
# openSUSE
sudo zypper addrepo https://packages.xtermium.com/xtermium.repo && sudo zypper install xtermium
```

## Flatpak repository: once

An OSTree repository under `https://packages.xtermium.com/flatpak/` (the same R2 bucket, key and secrets as apt and dnf; nothing new to set up), with the Flatpak of xtermium (`com.xtermium.XTermium`) on two branches: `stable` from the latest release's .deb and `nightly` from the nightly's. Flathub is not involved, except that the runtime (`org.gnome.Platform//51`) comes from it. At the bucket's root sit `xtermium.flatpakrepo` (the remote), `xtermium.flatpakref` and `xtermium-nightly.flatpakref` (one app each; both name Flathub as `RuntimeRepo`, so installing one adds Flathub when the computer lacks it). They carry the public key as a base64 line; `repo/flatpak.sh` refuses to run when it differs from `repo/xtermium.asc`.

The recipe is `repo/flatpak/com.xtermium.XTermium.yml` (the permissions, each with its reason, the MetaInfo and desktop file beside it); the tray's `libayatana-appindicator` comes from flathub/shared-modules, a submodule at a pinned commit (`git submodule update --remote repo/flatpak/shared-modules` to move it). `repo/flatpak.sh` does the rest, in a privileged Debian container (flatpak-builder needs bubblewrap):

1. Pulls what the repository holds now (`ostree pull --mirror`, from a remote that holds the key of `repo/xtermium.asc` and verifies every commit, so nothing altered in the bucket gets under the new summary's signature), because a repository has to keep the older commits' objects to keep its history.
2. Per branch, unless its head commit already says that version (its subject is `xtermium <version>`): unpacks the .deb, **checks the binary names the app id** and builds with flatpak-builder, **without a key**: the recipe's sources are other people's code (the `build` step has no secrets; `repo/flatpak-sign.sh` runs in the next step, after `repo/gpg.sh`). The nightly's version is `<release>+nightly.<build time>`, as in the apt repository.
3. `repo/flatpak-sign.sh` signs the new commits (`flatpak build-sign`), then `flatpak build-update-repo` prunes to the newest 3 commits of each branch (`KEEP`), makes the static deltas (so an update downloads a difference), and signs the summary. It writes the `.flatpakrepo` with `DefaultBranch` set to `stable` once that ref exists and `nightly` before, so `flatpak install xtermium com.xtermium.XTermium` never asks for a branch that isn't there.

**Trust.** The app runs the person's shell and agents on their computer (`--talk-name=org.freedesktop.Flatpak`, `--filesystem=host`, `--device=all`), so the sandbox is no protection: whoever can write the nightly pre-release gets code signed with the repository key and run by every nightly Flatpak user on update. That is the same trust as the apt and dnf nightly. The only gate is the app-id check below; there is no pinned checksum or human approval for the nightly. The MetaInfo says programs run outside the sandbox.

**A build that doesn't know the Flatpak is not published.** The app has to run its programs on the host (`flatpak-spawn --host`), stop its own updater and call itself as `flatpak run com.xtermium.XTermium`; a .deb from before that would give a Flatpak where the terminal only reaches the sandbox. What marks the support is the app id `com.xtermium.XTermium` in the binary (the app's own id is `com.xtermium.desktop`, so older builds don't have it). `repo/flatpak.sh` skips such a build with a notice (`FLATPAK_FORCE=1` overrides it, for tests) and the record counts it as handled. Until a release has it, `stable` doesn't exist and only `nightly` is offered; its `.flatpakref` is only uploaded once its branch exists.

**Records and jobs.** `repo/published-flatpak` (same lines as `repo/published`) says what the Flatpak jobs have handled; the apt and dnf jobs keep `repo/published`. The `plan` job compares each against the latest versions, so the Flatpak's first run happens although `repo/published` didn't change, and an hour with nothing new does nothing. The jobs: `flatpak` builds (an artifact of the whole repository, about 100 MB), `flatpak-publish` uploads and records, `try-flatpak` installs from the live repository.

**Upload order** (`repo/flatpak-upload.sh`), so someone reading while it runs always finds what the summary names: objects, deltas and summary parts first (named by their content: `immutable`), then the delta indexes, refs and `config`, then `summary`, `summary.sig`, `summary.idx`, `summary.idx.sig` last (`no-cache`), then the `.flatpakrepo` and `.flatpakref` files, and last what pruning removed. Mutable files are copied one by one: `aws s3 sync --size-only` would never replace a ref, whose size doesn't change. The apt and dnf syncs in `repo.yml` exclude `flatpak/*`, `*.flatpakrepo` and `*.flatpakref`: their `--delete` would remove all of it, and the Flatpak upload names only its own paths. There is a moment between `summary` and `summary.sig` where a client reading both fails to verify and tries again; R2 has no atomic multi-file write.

Install, as the wiki says:

```sh
flatpak install https://packages.xtermium.com/xtermium.flatpakref           # or xtermium-nightly.flatpakref
flatpak update com.xtermium.XTermium
flatpak run com.xtermium.XTermium
# or add the remote first
flatpak remote-add --if-not-exists xtermium https://packages.xtermium.com/xtermium.flatpakrepo
flatpak install xtermium com.xtermium.XTermium//nightly
```

Updates come from Flatpak, so the app's own updater is off in it (app `src/updater.rs`). RDP's H.264 decoder needs Flathub's `org.freedesktop.Platform.openh264//2.5.1`: the app declares it as an extension, but Flatpak looks for it only in the remote the app came from, so it is not fetched by itself (`flatpak install flathub org.freedesktop.Platform.openh264//2.5.1`; the wiki says so).

## Sources

- winget-pkgs policy on vanity URLs: https://github.com/microsoft/winget-pkgs/blob/master/doc/Policies.md
- winget hash mismatch guide: https://github.com/microsoft/winget-pkgs/blob/master/doc/ValidationFailureGuide.md
- Neovim's rolling nightly in winget-pkgs: https://github.com/microsoft/winget-pkgs/tree/master/manifests/n/Neovim/Neovim/Nightly
- wingetcreate token: https://github.com/microsoft/winget-create/blob/main/doc/token.md
- Chocolatey CPMR0024: https://docs.chocolatey.org/en-us/community-repository/moderation/package-validator/rules/cpmr0024/
- Chocolatey pre-releases share the id: https://docs.chocolatey.org/en-us/create/create-packages/
- Chocolatey moderation: https://docs.chocolatey.org/en-us/community-repository/moderation/
- Flatpak, hosting a repository: https://docs.flatpak.org/en/latest/hosting-a-repository.html
- Tauri and Flatpak: https://v2.tauri.app/distribute/flatpak/
- Homebrew 5.0.0 (Gatekeeper, `--no-quarantine`): https://brew.sh/2025/11/12/homebrew-5.0.0/
- AUR host key fingerprints: https://aur.archlinux.org
