#!/bin/bash
# claude_in_docker_start.sh
# Starts the container in the background. It restarts automatically after a
# reboot or crash until it is removed with claude_in_docker_stop.sh.
# Enable GPUs with: CLAUDE_DOCKER_GPUS=all ./claude_in_docker_start.sh

set -e

# readlink -f resolves symlinks, so the scripts also work when linked into a PATH folder.
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=claude_in_docker_config.sh
source "$SCRIPT_DIR/claude_in_docker_config.sh"

if container_running; then
    echo "Container '$CONTAINER_NAME' is already running."
    exit 0
fi

if ! docker image inspect "$IMAGE_NAME" >/dev/null 2>&1; then
    echo "Error: image '$IMAGE_NAME' not found. Run ./claude_in_docker_setup.sh first." >&2
    exit 1
fi

mkdir -p "$WORKSPACE_DIR" "$CONFIG_DIR"
touch "$HOME/.gitconfig"

# Remove a stopped container with the same name, if any.
docker rm -f "$CONTAINER_NAME" >/dev/null 2>&1 || true

GPU_ARGS=()
if [ -n "$GPUS" ]; then
    GPU_ARGS=(--gpus "$GPUS" --shm-size "$SHM_SIZE")
fi

# No --user: under rootless Docker, root in the container maps to your host
# user, so files written to the workspace are owned by you.
# CLAUDE_CONFIG_DIR keeps .claude.json (onboarding, trust, settings) inside
# the mounted config directory, so it survives stop/start.
echo "Starting container '$CONTAINER_NAME' in the background..."
docker run -d \
    --name "$CONTAINER_NAME" \
    --hostname claude-sandbox \
    --restart unless-stopped \
    "${GPU_ARGS[@]}" \
    -e HOME=/tmp/home \
    -e CLAUDE_CONFIG_DIR=/tmp/home/.claude \
    -v "$CONFIG_DIR":/tmp/home/.claude \
    -v "$HOME/.gitconfig":/tmp/home/.gitconfig:ro \
    -v "$WORKSPACE_DIR":/workspace \
    -w /workspace \
    "$IMAGE_NAME" \
    sleep infinity >/dev/null

if [ -n "$GPUS" ]; then
    if docker exec "$CONTAINER_NAME" nvidia-smi -L; then
        echo "GPU access OK."
    else
        echo "Warning: nvidia-smi failed inside the container. See the GPU section of README.md." >&2
    fi
fi

echo "Container started. Log in with: ./claude_in_docker_login.sh"
