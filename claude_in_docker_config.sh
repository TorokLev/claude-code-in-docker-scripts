#!/bin/bash
# shellcheck disable=SC2034  # variables are used by the scripts that source this file
# Shared settings for all claude_in_docker_*.sh scripts. Sourced, never run directly.
# Every value can be overridden from the environment, for example:
#   CLAUDE_DOCKER_GPUS=all ./claude_in_docker_start.sh

CONTAINER_NAME="${CLAUDE_DOCKER_CONTAINER:-claude-code-$USER}"
IMAGE_NAME="${CLAUDE_DOCKER_IMAGE:-claude-code-sandbox}"
WORKSPACE_DIR="${CLAUDE_DOCKER_WORKSPACE:-$HOME/claude-workspace}"
CONFIG_DIR="${CLAUDE_DOCKER_CONFIG:-$HOME/.claude}"

# GPUs passed to the container: empty = none, "all", or '"device=0,1"'.
GPUS="${CLAUDE_DOCKER_GPUS:-}"
# Shared memory for the container when GPUs are enabled (PyTorch DataLoader workers need it).
SHM_SIZE="${CLAUDE_DOCKER_SHM_SIZE:-8g}"

TMUX_SESSION="claude"

# Use the rootless Docker socket when DOCKER_HOST is unset, so the scripts work
# in a new terminal before ~/.bashrc has been sourced.
ROOTLESS_SOCKET="/run/user/$(id -u)/docker.sock"
if [ -z "${DOCKER_HOST:-}" ] && [ -S "$ROOTLESS_SOCKET" ]; then
    export DOCKER_HOST="unix://$ROOTLESS_SOCKET"
fi

container_running() {
    docker ps --format '{{.Names}}' | grep -Fxq "$CONTAINER_NAME"
}

require_running() {
    if ! container_running; then
        echo "Error: container '$CONTAINER_NAME' is not running. Run ./claude_in_docker_start.sh first." >&2
        exit 1
    fi
}
