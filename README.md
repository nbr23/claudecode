# claudecode

Docker images for running AI coding CLIs in a container. Images are built for `linux/amd64` and `linux/arm64`.

## Images

### `nbr23/claudecode`

Built from `Dockerfile` (Alpine), except `:all` which is built from `Dockerfile.antigravity` (Debian).

| Tag | Entrypoint | Contents |
| --- | --- | --- |
| `latest`, `claude`, `claude-code-<version>` | `claude` | Claude Code |
| `opencode`, `opencode-<version>` | `opencode` | OpenCode with the `opencode-gemini-auth` plugin |
| `codex`, `codex-<version>` | `codex` | OpenAI Codex CLI |
| `all` | none (`CMD sleep infinity`) | Claude Code, Codex, OpenCode and Antigravity CLI |

### `nbr23/antigravity`

Built from `Dockerfile.antigravity` (Debian).

| Tag | Command | Contents |
| --- | --- | --- |
| `latest` | `agy` | Antigravity CLI |

Tool versions come from `package.json` (Claude Code, Codex, OpenCode) and `Dockerfile.antigravity` (Antigravity CLI).

## Usage

All images run as user `node`. Mount the project under `/home/node/dev/`.

### Claude Code

```sh
touch ~/.claude.json
docker run --rm -ti \
  -v "$(pwd):/home/node/dev/${PWD##*/}" -w "/home/node/dev/${PWD##*/}" \
  -v ~/.claude:/home/node/.claude \
  -v ~/.claude.json:/home/node/.claude.json \
  nbr23/claudecode
```

Arguments after the image name are passed to `claude`, e.g. `nbr23/claudecode -p 'summarize this repo'`.

### OpenCode

```sh
docker run --rm -ti \
  -v "$(pwd):/home/node/dev/${PWD##*/}" -w "/home/node/dev/${PWD##*/}" \
  nbr23/claudecode:opencode
```

### Codex

```sh
docker run --rm -ti \
  -v "$(pwd):/home/node/dev/${PWD##*/}" -w "/home/node/dev/${PWD##*/}" \
  -v ~/.codex:/home/node/.codex \
  nbr23/claudecode:codex
```

### Antigravity CLI

```sh
docker run --rm -ti \
  -v "$(pwd):/home/node/dev/${PWD##*/}" -w "/home/node/dev/${PWD##*/}" \
  nbr23/antigravity
```

### Garmin Connect IQ

Every image ships the Connect IQ SDK in `/opt/connectiq-sdk` with `monkeyc` on `PATH`. The simulator runs in `nbr23/antigravity` and `nbr23/claudecode:all` only; see [Simulator](#simulator).

Device definitions need a Garmin login, so download them on the host with Garmin's SDK manager and mount them read-only. The files are the same on every OS; only the host path differs (`~/.Garmin/ConnectIQ` on Linux, `~/Library/Application Support/Garmin/ConnectIQ` on macOS):

```sh
ciq=~/.Garmin/ConnectIQ
docker run --rm -ti \
  -v "$(pwd):/home/node/dev/${PWD##*/}" -w "/home/node/dev/${PWD##*/}" \
  -v "$ciq/Devices:/home/node/.Garmin/ConnectIQ/Devices:ro" \
  -v "$ciq/Fonts:/home/node/.Garmin/ConnectIQ/Fonts:ro" \
  nbr23/claudecode
```

Inside the container, generate a developer key once and build:

```sh
openssl genrsa -out developer_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt
monkeyc -d <device-id> -f monkey.jungle -o bin/app.prg -y developer_key.der
```

#### Simulator

`nbr23/antigravity` and `nbr23/claudecode:all` include the simulator's libraries, Xvfb, ImageMagick and `xdotool`, so it can run headless:

```sh
Xvfb :99 -screen 0 1280x1400x24 &
export DISPLAY=:99
connectiq &
monkeydo bin/app.prg <device-id> &
import -window root screenshot.png
```

Wait for the simulator window before running `monkeydo`, and for the app to load before taking the screenshot. Garmin only publishes an x86-64 build, so `linux/arm64` containers need a host that can run amd64 binaries (Rosetta in Docker Desktop, or QEMU binfmt).

### All-in-one

`nbr23/claudecode:all` stays idle by default; start it detached and exec into it:

```sh
docker run -d --name agents \
  -v "$(pwd):/home/node/dev/${PWD##*/}" -w "/home/node/dev/${PWD##*/}" \
  nbr23/claudecode:all
docker exec -ti agents claude
```

## Android builds

All images ship a JDK, `adb` and `sdkmanager`. SDK packages are not included: `ANDROID_HOME` is `/opt/android-sdk`, so mount a named volume there to keep them between containers.

```sh
docker run --rm -ti -v android-sdk:/opt/android-sdk \
  --entrypoint bash nbr23/claudecode
sdkmanager --licenses
sdkmanager "platforms;android-$ANDROID_PLATFORM_VERSION" \
  "build-tools;$ANDROID_BUILD_TOOLS_VERSION"
```

Both variables are set in the image to the current stable release. Install other versions if the project's `compileSdk` or `buildToolsVersion` needs them.

Google only publishes x86-64 Linux build tools, so `linux/arm64` containers need a host that can run amd64 binaries (Rosetta in Docker Desktop, or QEMU binfmt).

## Building

Images are defined in `docker-bake.hcl`. The version variables have no defaults and must be set:

```sh
export CLAUDE_VERSION="$(jq -r '.devDependencies["@anthropic-ai/claude-code"]' package.json)"
export OPENCODE_VERSION="$(jq -r '.devDependencies["@opencode/cli"]' package.json)"
export OPENCODE_GEMINI_AUTH_VERSION="$(jq -r '.devDependencies["opencode-gemini-auth"]' package.json)"
export CODEX_VERSION="$(jq -r '.dependencies["@openai/codex"]' package.json)"

docker buildx bake                # everything
docker buildx bake claudecode     # claude, opencode, codex, all
docker buildx bake antigravity    # nbr23/antigravity
```

To load a single target into the local image store, restrict it to one platform:

```sh
docker buildx bake claude --load --set '*.platform=linux/amd64'
```

To build the all-in-one image as `nbr23/claudecode:test` and compare its CLI versions with the pinned ones, or run only the comparison on an existing image:

```sh
./test-harness.sh
./test-harness.sh nbr23/claudecode:all
```

## License

MIT
