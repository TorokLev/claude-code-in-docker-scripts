#!/bin/bash
# claude_in_docker_setup.sh
# Prepares rootless Docker and builds the image.
# Usage: ./claude_in_docker_setup.sh [--rebuild]
#   --rebuild  rebuild the image from scratch, which also updates Claude Code

set -e

# readlink -f resolves symlinks, so the scripts also work when linked into a PATH folder.
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

REBUILD=0
case "${1:-}" in
    "") ;;
    --rebuild) REBUILD=1 ;;
    *) echo "Usage: $0 [--rebuild]" >&2; exit 1 ;;
esac

CURRENT_USER=$(whoami)
CURRENT_UID=$(id -u)

echo "0. Checking rootless Docker prerequisites..."
if ! grep -q "^${CURRENT_USER}:" /etc/subuid 2>/dev/null || ! grep -q "^${CURRENT_USER}:" /etc/subgid 2>/dev/null; then
    echo "   Missing subuid/subgid entries for user: $CURRENT_USER"
    echo "   Requesting sudo access to configure user namespace mappings..."

    # Unique start ID per user to avoid collisions on multi-user systems.
    # The modulo keeps large LDAP/AD UIDs inside the 32-bit range.
    SAFE_UID=$(( CURRENT_UID % 10000 ))
    START_ID=$(( 1000000 + SAFE_UID * 65536 ))

    sudo sh -c "echo '${CURRENT_USER}:${START_ID}:65536' >> /etc/subuid"
    sudo sh -c "echo '${CURRENT_USER}:${START_ID}:65536' >> /etc/subgid"
    echo "   Added subuid and subgid entries."
else
    echo "   Subuid/subgid entries found."
fi

echo "1. Checking rootless Docker service..."
if systemctl --user cat docker >/dev/null 2>&1; then
    if ! systemctl --user is-active --quiet docker; then
        echo "   Service installed but stopped. Starting it..."
        systemctl --user start docker
        sleep 2
    fi
    echo "   Rootless Docker service is running."
else
    if ! command -v dockerd-rootless-setuptool.sh >/dev/null 2>&1; then
        echo "ERROR: dockerd-rootless-setuptool.sh not found." >&2
        echo "       Install the docker-ce-rootless-extras package first." >&2
        exit 1
    fi
    echo "   Rootless Docker service not found. Installing..."
    dockerd-rootless-setuptool.sh install

    echo "   Enabling lingering so Docker keeps running after logout..."
    loginctl enable-linger "$CURRENT_USER"

    echo "   Starting the rootless Docker daemon..."
    systemctl --user daemon-reload
    systemctl --user enable --now docker
    sleep 2
fi

echo "2. Checking Docker daemon connection..."
export DOCKER_HOST="unix:///run/user/${CURRENT_UID}/docker.sock"

if ! docker info >/dev/null 2>&1; then
    echo "ERROR: cannot connect to the rootless Docker daemon at $DOCKER_HOST." >&2
    exit 1
fi

if ! grep -q "DOCKER_HOST=unix:///run/user" ~/.bashrc 2>/dev/null; then
    echo "   Adding DOCKER_HOST to ~/.bashrc for future sessions..."
    {
        echo ''
        echo '# Rootless Docker socket'
        # shellcheck disable=SC2016  # $(id -u) is expanded when .bashrc runs
        echo 'export DOCKER_HOST="unix:///run/user/$(id -u)/docker.sock"'
    } >> ~/.bashrc
fi
echo "   Connected to rootless Docker."

# shellcheck source=claude_in_docker_config.sh
source "$SCRIPT_DIR/claude_in_docker_config.sh"

echo "3. Checking Claude directories..."
mkdir -p "$WORKSPACE_DIR"
mkdir -p "$CONFIG_DIR"
# Without this file Docker would create .gitconfig as a directory when mounting it.
touch "$HOME/.gitconfig"

if [ "$REBUILD" -eq 1 ] || ! docker image inspect "$IMAGE_NAME" >/dev/null 2>&1; then
    echo "4. Building image '$IMAGE_NAME'..."
    for f in Dockerfile tmux.conf; do
        if [ ! -f "$SCRIPT_DIR/$f" ]; then
            echo "ERROR: $SCRIPT_DIR/$f not found." >&2
            echo "       Dockerfile and tmux.conf must be in the same folder as this script." >&2
            exit 1
        fi
    done
    BUILD_ARGS=()
    if [ "$REBUILD" -eq 1 ]; then
        BUILD_ARGS=(--pull --no-cache)
    fi
    # --network=host avoids DNS problems of the rootless network stack during the build.
    docker build --network=host "${BUILD_ARGS[@]}" -t "$IMAGE_NAME" "$SCRIPT_DIR"
    echo "   Image built."
    if container_running; then
        echo "   The running container still uses the old image."
        echo "   Restart it: ./claude_in_docker_stop.sh && ./claude_in_docker_start.sh"
    fi
else
    echo "4. Image '$IMAGE_NAME' already exists. Use --rebuild to rebuild it."
fi

if command -v nvidia-smi >/dev/null 2>&1; then
    echo "   NVIDIA GPU detected. See the GPU section of README.md to enable it."
fi

echo "--------------------------------------------------------"
echo "Setup complete. Your workspace is mapped to: $WORKSPACE_DIR"
echo "Start the container with: ./claude_in_docker_start.sh"
