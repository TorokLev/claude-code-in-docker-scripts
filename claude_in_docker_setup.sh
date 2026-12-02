#!/bin/bash
# setup.sh

IMAGE_NAME="claude-code-sandbox"
WORKSPACE_DIR="$HOME/claude-workspace"
CONFIG_DIR="$HOME/.claude"

echo "1. Checking directories..."
mkdir -p "$WORKSPACE_DIR"
mkdir -p "$CONFIG_DIR"
# Touch .gitconfig to prevent Docker from creating it as a directory if it doesn't exist
touch "$HOME/.gitconfig"

if ! docker image inspect "$IMAGE_NAME" >/dev/null 2>&1; then
    echo "2. Image '$IMAGE_NAME' not found. Building it now..."
    
    # Create a temporary workspace for the build
    BUILD_DIR=$(mktemp -d)
    cat << 'EOF' > "$BUILD_DIR/Dockerfile"
FROM node:22-slim
RUN apt-get update && apt-get install -y git curl jq && rm -rf /var/lib/apt/lists/*
RUN npm install -g @anthropic-ai/claude-code
WORKDIR /workspace
# Keep the container running in the background
CMD ["tail", "-f", "/dev/null"]
EOF

    docker build -t "$IMAGE_NAME" "$BUILD_DIR"
    rm -rf "$BUILD_DIR"
    echo "Image built successfully."
else
    echo "2. Image '$IMAGE_NAME' already exists. Skipping build."
fi

echo "Setup complete! Your workspace is mapped to: $WORKSPACE_DIR"