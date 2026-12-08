FROM python:3.12-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
        git curl jq ca-certificates unzip tmux procps less \
    && rm -rf /var/lib/apt/lists/*

# Native installer. It installs into /root/.local, so copy the real binary to a global path.
RUN curl -fsSL https://claude.ai/install.sh | bash \
    && install -m 755 "$(readlink -f /root/.local/bin/claude)" /usr/local/bin/claude \
    && rm -rf /root/.local/bin/claude /root/.local/share/claude \
    && claude --version

# HOME is /tmp/home at runtime and the auto-updater cannot replace /usr/local/bin/claude.
# Update Claude Code by rebuilding: ./claude_in_docker_setup.sh --rebuild
ENV DISABLE_AUTOUPDATER=1

COPY tmux.conf /etc/tmux.conf

WORKDIR /workspace
CMD ["sleep", "infinity"]
