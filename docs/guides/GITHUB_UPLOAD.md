# Uploading the source to GitHub

The source archive contains the contents of the repository, including hidden `.github` configuration and `.gitignore`. It excludes `.git`, dependency directories, generated builds, runtime floor state, private environment files and raw experiment runs.

## Recommended upload with Git

Extract the archive, open a terminal in the extracted project directory, and run:

```sh
git init
git add .
git status --short
git commit -m "Initial Call10 and AMRE research preview"
git branch -M main
```

Create an empty GitHub repository (suggested name: `call10-amre`). Do not initialize it with a separate README, license or gitignore. Copy the HTTPS/SSH remote URL GitHub provides, then run:

```sh
git remote add origin YOUR_GITHUB_REPOSITORY_URL
git push -u origin main
```

Replace the remote placeholder with your actual URL. Authenticate through your normal Git/GitHub credential flow; never put an access token in these files or the remote URL.

The browser upload interface can omit hidden files when selecting folders. Prefer Git so `.github/workflows/ci.yml`, issue templates and `.gitignore` are included. If using browser upload, upload the extracted source files, not just the ZIP.

## Repository settings after upload

Review the Actions run and resolve any environment-specific failures; hosted CI has not run until after upload. Enable private vulnerability reporting and branch protection if available. Add a repository description identifying this as an experimental RTC research laboratory. Suggested topics: `webrtc`, `livekit`, `flutter`, `push-to-talk`, `network-resilience`, `research`.

Use a pre-release tag such as `v0.1.0-preview` when you are ready to make a release. Do not advertise unmeasured research targets as achieved results. See [SECURITY](../../SECURITY.md) before exposing any service beyond localhost.
