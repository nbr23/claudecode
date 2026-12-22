FROM node:26-alpine3.24@sha256:5ad993aa6dbdfde1ee44f2e9d3cfba127e9985815965d4269b7ade77b54a8392 AS base

USER root

RUN apk add --no-cache \
    git \
    ripgrep \
    bash \
    less \
    most \
    procps \
    fzf \
    zsh \
    mandoc \
    unzip \
    gnupg \
    wget \
    curl \
    jq \
    linux-headers \
    build-base \
    iptables \
    ipset \
    iproute2 \
    bind-tools \
    coreutils \
    grep \
    tzdata

RUN apk add --no-cache \
    python3 \
    python3-dev \
    py3-pip \
    py3-virtualenv \
    go \
    rust \
    cargo \
    sqlite \
    postgresql-client \
    mysql-client \
    redis

RUN apk add --no-cache \
    aws-cli \
    docker-cli \
    docker-cli-buildx \
    docker-cli-compose \
    yq \
    pngquant \
    imagemagick \
    rsvg-convert \
    exiftool \
    ffmpeg \
    sox \
    rubberband \
    graphviz \
    poppler-utils \
    font-noto

RUN apk add --no-cache \
    clang \
    cmake \
    ninja \
    gcompat

RUN apk add --no-cache \
    chromium \
    chromium-swiftshader \
    nss \
    freetype \
    harfbuzz \
    ca-certificates \
    ttf-freefont \
    font-noto-emoji \
    xvfb \
    mesa-dri-gallium \
    mesa-gl

RUN apk add --no-cache \
    sed \
    gawk \
    findutils \
    diffutils \
    tar \
    xz \
    zstd \
    zip \
    openssh-client-default \
    rsync \
    socat \
    lsof \
    psmisc \
    ncurses-terminfo-base \
    shellcheck \
    shfmt \
    actionlint \
    android-tools \
    file \
    binutils \
    fd \
    tree \
    just

# ENV FLUTTER_HOME=/opt/flutter
# ENV PATH="${FLUTTER_HOME}/bin:${PATH}"

# RUN git clone https://github.com/flutter/flutter.git -b stable --depth 1 /opt/flutter && \
#     chown -R node:node /opt/flutter

# USER node
# RUN cd /opt/flutter && \
#     flutter precache --linux && \
#     flutter config --no-analytics

USER root

FROM eclipse-temurin:25-jdk-alpine-3.24@sha256:22edbb1021420ae6e248519d1af07577742314d67d4c60fcbb2e285b7e47fa78 AS java

FROM base AS reversing-tools
SHELL ["/bin/bash", "-euo", "pipefail", "-c"]
COPY --from=java /opt/java/openjdk /opt/java/openjdk
ENV JAVA_HOME=/opt/java/openjdk
ENV PATH="${JAVA_HOME}/bin:${PATH}"
# renovate: datasource=github-releases depName=iBotPeaches/Apktool
ARG APKTOOL_VERSION=3.0.3
# renovate: datasource=github-releases depName=skylot/jadx
ARG JADX_VERSION=1.5.7
# renovate: datasource=github-releases depName=google/bundletool
ARG BUNDLETOOL_VERSION=1.18.3
# renovate: datasource=github-releases depName=NationalSecurityAgency/ghidra
ARG GHIDRA_VERSION=Ghidra_12.2_build
RUN apk add --no-cache zlib-dev
COPY install-tools.sh /tmp/install-tools.sh
RUN bash /tmp/install-tools.sh

FROM base AS terraform
WORKDIR /tmp
# renovate: datasource=github-releases depName=hashicorp/terraform
ARG TERRAFORM_VERSION=1.17.3
RUN ARCH=$(uname -m | sed 's/x86_64/amd64/;s/aarch64/arm64/') && \
    wget -q "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_${ARCH}.zip" && \
    unzip "terraform_${TERRAFORM_VERSION}_linux_${ARCH}.zip" && \
    mv terraform /usr/local/bin/ && \
    rm "terraform_${TERRAFORM_VERSION}_linux_${ARCH}.zip"

FROM base AS terragrunt
# renovate: datasource=github-releases depName=gruntwork-io/terragrunt
ARG TERRAGRUNT_VERSION=1.2.4
RUN ARCH=$(uname -m | sed 's/x86_64/amd64/;s/aarch64/arm64/') && \
    curl -L "https://github.com/gruntwork-io/terragrunt/releases/download/v${TERRAGRUNT_VERSION}/terragrunt_linux_${ARCH}" -o /usr/local/bin/terragrunt && \
    chmod +x /usr/local/bin/terragrunt

FROM base AS kubectl
WORKDIR /tmp
# renovate: datasource=github-releases depName=kubernetes/kubernetes
ARG KUBECTL_VERSION=1.37.4
RUN ARCH=$(uname -m | sed 's/x86_64/amd64/;s/aarch64/arm64/') && \
    curl -LO "https://dl.k8s.io/release/v${KUBECTL_VERSION}/bin/linux/${ARCH}/kubectl" && \
    chmod +x kubectl && \
    mv kubectl /usr/local/bin/

FROM base AS helm
WORKDIR /tmp
# renovate: datasource=github-releases depName=helm/helm
ARG HELM_VERSION=4.3.3
RUN ARCH=$(uname -m | sed 's/x86_64/amd64/;s/aarch64/arm64/') && \
    wget -q "https://get.helm.sh/helm-v${HELM_VERSION}-linux-${ARCH}.tar.gz" && \
    tar -zxf "helm-v${HELM_VERSION}-linux-${ARCH}.tar.gz" && \
    mv "linux-${ARCH}/helm" /usr/local/bin/ && \
    rm -rf "linux-${ARCH}" "helm-v${HELM_VERSION}-linux-${ARCH}.tar.gz"

FROM base AS gcloud
WORKDIR /tmp
# renovate: datasource=custom.gcloud-sdk depName=google-cloud-cli
ARG GCLOUD_VERSION=595.0.0
RUN ARCH=$(uname -m | sed 's/x86_64/x86_64/;s/aarch64/arm/') && \
    curl -O "https://dl.google.com/dl/cloudsdk/channels/rapid/downloads/google-cloud-cli-${GCLOUD_VERSION}-linux-${ARCH}.tar.gz" && \
    tar -xf "google-cloud-cli-${GCLOUD_VERSION}-linux-${ARCH}.tar.gz" && \
    ./google-cloud-sdk/install.sh --quiet --path-update false && \
    ./google-cloud-sdk/bin/gcloud components install gke-gcloud-auth-plugin --quiet && \
    mv google-cloud-sdk /opt/ && \
    rm -f "google-cloud-cli-${GCLOUD_VERSION}-linux-${ARCH}.tar.gz"

FROM base AS hugo
WORKDIR /tmp
# Upstream extended binary is glibc-linked; it runs through gcompat, which `hugo version` verifies at build time
# renovate: datasource=github-releases depName=gohugoio/hugo
ARG HUGO_VERSION=0.172.0
RUN ARCH=$(uname -m | sed 's/x86_64/amd64/;s/aarch64/arm64/') && \
    curl -L "https://github.com/gohugoio/hugo/releases/download/v${HUGO_VERSION}/hugo_extended_${HUGO_VERSION}_linux-${ARCH}.tar.gz" -o hugo.tar.gz && \
    tar -zxf hugo.tar.gz hugo && \
    mv hugo /usr/local/bin/ && \
    rm hugo.tar.gz && \
    hugo version

FROM base AS gh
WORKDIR /tmp
# renovate: datasource=git-tags depName=https://github.com/cli/cli.git
ARG GH_VERSION=2.107.0
ARG TARGETARCH
RUN curl -fsSL "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_${TARGETARCH}.tar.gz" -o gh.tar.gz && \
    tar -zxf gh.tar.gz --strip-components=2 "gh_${GH_VERSION}_linux_${TARGETARCH}/bin/gh" && \
    mv gh /usr/local/bin/ && \
    rm gh.tar.gz

FROM base AS hadolint
# renovate: datasource=github-releases depName=hadolint/hadolint
ARG HADOLINT_VERSION=2.16.1
RUN ARCH=$(uname -m | sed 's/aarch64/arm64/') && \
    curl -L "https://github.com/hadolint/hadolint/releases/download/v${HADOLINT_VERSION}/hadolint-linux-${ARCH}" -o /usr/local/bin/hadolint && \
    chmod +x /usr/local/bin/hadolint

FROM base AS duckdb
WORKDIR /tmp
# renovate: datasource=github-releases depName=duckdb/duckdb
ARG DUCKDB_VERSION=2.0.1
RUN ARCH=$(uname -m | sed 's/x86_64/amd64/;s/aarch64/arm64/') && \
    curl -fsSL "https://github.com/duckdb/duckdb/releases/download/v${DUCKDB_VERSION}/duckdb-cli-linux-${ARCH}-musl.tar.gz" -o duckdb.tar.gz && \
    tar -zxf duckdb.tar.gz duckdb && \
    mv duckdb /usr/local/bin/ && \
    rm duckdb.tar.gz

FROM base AS gitleaks
# renovate: datasource=github-releases depName=gitleaks/gitleaks
ARG GITLEAKS_VERSION=8.30.1
RUN ARCH=$(uname -m | sed 's/x86_64/x64/;s/aarch64/arm64/') && \
    curl -L "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_${ARCH}.tar.gz" | tar -zx -C /usr/local/bin gitleaks

FROM base AS glow
WORKDIR /tmp
# renovate: datasource=github-releases depName=charmbracelet/glow
ARG GLOW_VERSION=3.1.0
RUN ARCH=$(uname -m | sed 's/aarch64/arm64/') && \
    curl -fsSL "https://github.com/charmbracelet/glow/releases/download/v${GLOW_VERSION}/glow_${GLOW_VERSION}_Linux_${ARCH}.tar.gz" -o glow.tar.gz && \
    tar -zxf glow.tar.gz --strip-components=1 "glow_${GLOW_VERSION}_Linux_${ARCH}/glow" && \
    mv glow /usr/local/bin/ && \
    rm glow.tar.gz

FROM base AS connectiq
WORKDIR /tmp
# renovate: datasource=custom.connectiq-sdk depName=connectiq-sdk
ARG CONNECTIQ_SDK_VERSION=9.3.1-2026-12-07-7ab200325
RUN curl -fsSL --retry 3 "https://developer.garmin.com/downloads/connect-iq/sdks/connectiq-sdk-lin-${CONNECTIQ_SDK_VERSION}.zip" -o sdk.zip && \
    unzip -q sdk.zip -d /opt/connectiq-sdk && \
    rm sdk.zip

FROM base AS android-tools
WORKDIR /tmp
# Release 21.0; from 22.0 on Google bundles an x86-64 `android` binary, and 24.0 turns sdkmanager into a shim over it
ARG ANDROID_CMDLINE_TOOLS_VERSION=15641748
RUN curl -fsSL --retry 3 "https://dl.google.com/android/repository/commandlinetools-linux-${ANDROID_CMDLINE_TOOLS_VERSION}_latest.zip" -o cmdline-tools.zip && \
    unzip -q cmdline-tools.zip && \
    mv cmdline-tools /opt/android-cmdline-tools && \
    rm cmdline-tools.zip && \
    printf '#!/usr/bin/env bash\nset -euo pipefail\nexec /opt/android-cmdline-tools/bin/sdkmanager --sdk_root="$ANDROID_HOME" "$@"\n' > /usr/local/bin/sdkmanager && \
    chmod +x /usr/local/bin/sdkmanager

FROM --platform=linux/amd64 debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979 AS amd64-glibc

FROM base AS runtime

USER root

COPY --from=java /opt/java/openjdk /opt/java/openjdk
COPY --from=reversing-tools /opt/reversing /opt/reversing
COPY --from=connectiq /opt/connectiq-sdk /opt/connectiq-sdk
ENV JAVA_HOME=/opt/java/openjdk
ENV GHIDRA_INSTALL_DIR=/opt/reversing/ghidra
ENV PATH="${JAVA_HOME}/bin:/opt/connectiq-sdk/bin:/opt/reversing/bin:/opt/reversing/jadx/bin:/opt/reversing/ghidra/support:${PATH}"
RUN sed -i 's|^export PATH="\([^"]*\)"$|export PATH="${PATH:-\1}"|' /etc/profile && \
    bash -lc 'monkeyc --version'

ARG TZ=America/New_York
ENV TZ=${TZ}

ENV TERM=xterm-256color
ENV SHELL=/bin/bash

ENV CLAUDE_CODE_ENABLE_TELEMETRY=0
# ENV CLAUDE_CODE_NO_FLICKER=1
ENV DISABLE_ERROR_REPORTING=1
ENV DISABLE_TELEMETRY=1
ENV DISABLE_AUTOUPDATER=1
ENV USE_BUILTIN_RIPGREP=0
ENV CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY=1
ENV CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1

ENV PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1
ENV PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH=/usr/bin/chromium
ENV PLAYWRIGHT_BROWSERS_PATH=/usr/local/ms-playwright
ENV PUPPETEER_SKIP_CHROMIUM_DOWNLOAD=true
ENV PUPPETEER_EXECUTABLE_PATH=/usr/bin/chromium
# The chromium launcher appends this to its flags; the sandbox cannot run inside a container
ENV CHROMIUM_USER_FLAGS=--no-sandbox
ENV NPM_CONFIG_PREFIX=/usr/local/share/npm-global
ENV PATH="/usr/local/share/npm-global/bin:${PATH}"
ENV NODE_PATH=/usr/local/share/npm-global/lib/node_modules

RUN mkdir -p /usr/local/share/npm-global /usr/local/ms-playwright && \
    chown -R node:node /usr/local/share/npm-global /usr/local/ms-playwright

USER node

# renovate: datasource=npm depName=mongosh
ARG MONGOSH_VERSION=2.14.3
RUN npm install -g pnpm @playwright/mcp chrome-devtools-mcp playwright puppeteer sharp sharp-cli tsx typescript @mermaid-js/mermaid-cli "mongosh@${MONGOSH_VERSION}" && \
    mongosh --version

RUN npx playwright install ffmpeg

USER root
RUN printf '#define _GNU_SOURCE\n#include <sys/syscall.h>\n#include <unistd.h>\nssize_t posix_getdents(unsigned int fd, void *buf, size_t buflen, long *basep) { return syscall(SYS_getdents64, fd, buf, buflen); }\n' > /tmp/pgd.c \
    && cc -shared -fPIC -nostartfiles -o /usr/lib/posix_getdents.so /tmp/pgd.c \
    && rm /tmp/pgd.c
ENV LD_PRELOAD=/usr/lib/posix_getdents.so

RUN mkdir -p /home/node/.tools && \
    chown -R node:node /home/node/.tools && \
    mkdir -p /home/node/.config/gcloud && \
    chown -R node:node /home/node/.config

# Docker Desktop on macOS intermittently reports bind-mount roots as uid 0 (docker/desktop-feedback#628); drop once fixed upstream
RUN git config --system --add safe.directory '/home/node/dev/*'

COPY --from=terraform /usr/local/bin/terraform /usr/local/bin/
COPY --from=terragrunt /usr/local/bin/terragrunt /usr/local/bin/
COPY --from=kubectl /usr/local/bin/kubectl /usr/local/bin/
COPY --from=helm /usr/local/bin/helm /usr/local/bin/
COPY --from=hugo /usr/local/bin/hugo /usr/local/bin/
COPY --from=gh /usr/local/bin/gh /usr/local/bin/
COPY --from=hadolint /usr/local/bin/hadolint /usr/local/bin/
COPY --from=duckdb /usr/local/bin/duckdb /usr/local/bin/
COPY --from=gitleaks /usr/local/bin/gitleaks /usr/local/bin/
COPY --from=glow /usr/local/bin/glow /usr/local/bin/
COPY --from=gcloud /opt/google-cloud-sdk /opt/google-cloud-sdk
COPY --from=android-tools /opt/android-cmdline-tools /opt/android-cmdline-tools
COPY --from=android-tools /usr/local/bin/sdkmanager /usr/local/bin/
ENV ANDROID_HOME=/opt/android-sdk
# Google ships aapt2 and the SDK build tools for Linux as x86-64 glibc binaries only; arm64 hosts run them through Rosetta or QEMU
RUN --mount=type=bind,from=amd64-glibc,source=/usr/lib/x86_64-linux-gnu,target=/mnt/amd64 \
    if [ "$(uname -m)" = aarch64 ]; then \
      mkdir -p /lib/x86_64-linux-gnu /lib64 && \
      for lib in ld-linux-x86-64.so.2 libc.so.6 libm.so.6 libdl.so.2 libpthread.so.0 librt.so.1 libgcc_s.so.1 libstdc++.so.6 libz.so.1; do \
        cp -L "/mnt/amd64/$lib" /lib/x86_64-linux-gnu/ || exit 1; \
      done && \
      ln -s /lib/x86_64-linux-gnu/ld-linux-x86-64.so.2 /lib64/ld-linux-x86-64.so.2; \
    fi
# A new named volume mounted here inherits this ownership
RUN sdkmanager --version && install -d -o node -g node "$ANDROID_HOME"
# renovate: datasource=custom.android-platform depName=android-platform
ARG ANDROID_PLATFORM_VERSION=37.2
# renovate: datasource=custom.android-build-tools depName=android-build-tools
ARG ANDROID_BUILD_TOOLS_VERSION=37.0.0
ENV ANDROID_PLATFORM_VERSION=${ANDROID_PLATFORM_VERSION}
ENV ANDROID_BUILD_TOOLS_VERSION=${ANDROID_BUILD_TOOLS_VERSION}

RUN ln -s /opt/google-cloud-sdk/bin/gcloud /usr/local/bin/gcloud && \
    ln -s /opt/google-cloud-sdk/bin/gsutil /usr/local/bin/gsutil && \
    ln -s /opt/google-cloud-sdk/bin/bq /usr/local/bin/bq && \
    ln -s /opt/google-cloud-sdk/bin/gke-gcloud-auth-plugin /usr/local/bin/gke-gcloud-auth-plugin && \
    ln -s /usr/local/bin/glow /usr/local/bin/md

ENV USE_GKE_GCLOUD_AUTH_PLUGIN=True

COPY --from=ghcr.io/astral-sh/uv:0.13.15 /uv /uvx /bin/

USER node

FROM runtime AS claude

ARG CLAUDE_VERSION
RUN curl -fsSL https://claude.ai/install.sh | bash -s ${CLAUDE_VERSION}
ENV PATH="/home/node/.local/bin:${PATH}"
WORKDIR /home/node
ENTRYPOINT ["claude"]

FROM runtime AS opencode

ARG OPENCODE_VERSION
ARG OPENCODE_GEMINI_AUTH_VERSION
RUN curl -fsSL https://opencode.ai/v2/install | bash -s -- \
      --version "${OPENCODE_VERSION}" \
      --no-modify-path && \
    mkdir -p /home/node/.local && \
    mv /home/node/.opencode /home/node/.local/opencode
ENV PATH="/home/node/.local/bin:/home/node/.local/opencode/bin:${PATH}"
RUN opencode plugin add "opencode-gemini-auth@${OPENCODE_GEMINI_AUTH_VERSION}" && \
    opencode --version
WORKDIR /home/node
ENTRYPOINT ["opencode"]

FROM runtime AS codex

# Codex bundles its own bwrap but warns on every start when the system one is missing
USER root
RUN apk add --no-cache bubblewrap
USER node

ARG CODEX_VERSION
WORKDIR /home/node/.tools
RUN npm install @openai/codex@${CODEX_VERSION}
ENV PATH="/home/node/.tools/node_modules/.bin:${PATH}"
WORKDIR /home/node
ENTRYPOINT ["codex"]

FROM runtime AS copilot

ARG COPILOT_VERSION
WORKDIR /home/node/.tools
RUN npm install @github/copilot@${COPILOT_VERSION}
ENV PATH="/home/node/.tools/node_modules/.bin:${PATH}"
WORKDIR /home/node
ENTRYPOINT ["copilot"]

FROM claude
