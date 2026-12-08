# Claude-code-in-docker

Claude Code can read and write any file your user account can reach. These scripts run Claude Code in a rootless Docker container that sees only two host folders: its workspace and its configuration folder.

Rootless Docker runs the Docker daemon under your own user account. Root inside the container maps to your user on the host, so a process that escapes the container has your permissions only, and files Claude creates in the workspace are owned by you.

## Files

| File | Purpose |
|---|---|
| `claude_in_docker_setup.sh` | Sets up rootless Docker and builds the image. `--rebuild` rebuilds it and updates Claude Code. |
| `claude_in_docker_start.sh` | Starts the container in the background. |
| `claude_in_docker_login.sh` | Attaches to the shared Claude Code session. |
| `claude_in_docker_bash.sh` | Opens a bash shell in the container. |
| `claude_in_docker_stop.sh` | Stops and removes the container. |
| `claude_in_docker_config.sh` | Shared settings, sourced by all scripts. |
| `Dockerfile`, `tmux.conf`, `.dockerignore` | Image definition. |

## Prerequisites

- Linux with systemd.
- Docker with the rootless extras (`docker-ce-rootless-extras` package on Debian and Ubuntu).
- sudo rights for the first setup, to add the subuid/subgid entries.
- A Claude Pro, Max, Team or Enterprise subscription, or an API key from the Claude Console.
- For GPU use: an NVIDIA GPU, its driver and the NVIDIA Container Toolkit (see [GPU](#gpu)).

## Quick start

```bash
./claude_in_docker_setup.sh     # once
source ~/.bashrc                # once, after the first setup
./claude_in_docker_start.sh
./claude_in_docker_login.sh
```

On the first login Claude Code asks you to log in and to trust the `/workspace` folder (see [Authentication](#authentication)).

## Daily use

### Start and stop

`claude_in_docker_start.sh` starts the container as a daemon. It keeps running after you log out, and Docker restarts it after a reboot. `claude_in_docker_stop.sh` removes it. Your workspace, login and conversation history stay on the host.

### Log in from several places

`claude_in_docker_login.sh` runs Claude Code inside a tmux session in the container. Every login attaches to the same session, from any terminal and from any machine that can reach the server over SSH. All attached terminals show the same screen and accept input. The window takes the size of the terminal used most recently.

| Keys | Effect |
|---|---|
| `Ctrl+B` then `D` | Detach. Claude keeps running and you can log in again later. |
| `Ctrl+C` | Interrupts Claude for everyone attached. Press twice to quit Claude. |
| `Esc` | Stops Claude's current action. |
| `/exit` | Quits Claude and ends the session. The next login starts a new one. |

Arguments to the login script go to `claude` when the session is created:

```bash
./claude_in_docker_login.sh --continue          # resume the last conversation
./claude_in_docker_login.sh --resume            # pick an earlier conversation
./claude_in_docker_login.sh --remote-control    # see Remote Control below
```

If the session is already running, the arguments are ignored. Type `/exit` in Claude first.

### Shell access

`claude_in_docker_bash.sh` opens a bash shell in `/workspace`, for example to check files, install packages or run `nvidia-smi`. Packages installed this way are lost when the container is removed. Add permanent tools to the `Dockerfile` and rebuild.

## Authentication

### Subscription login (OAuth)

On the first login, run `/login` in Claude and choose your Claude account. The container has no browser, so Claude prints a URL. Open it in a browser on any machine, approve access, and paste the code back into the terminal. The login is stored in the configuration folder and persists across restarts.

### Long-lived token

For headless use, create a token once:

```bash
./claude_in_docker_bash.sh
claude setup-token
```

Store the token and pass it to the container as `CLAUDE_CODE_OAUTH_TOKEN`, by adding `-e CLAUDE_CODE_OAUTH_TOKEN` to the `docker run` command in `claude_in_docker_start.sh` and exporting the variable before starting. Keep the token secret. It gives access to your subscription.

### API key

An API key from the Claude Console (Settings, API keys) is billed per token. Pass it with `-e ANTHROPIC_API_KEY` in the same way. If both a subscription login and an API key are present, Claude may use the API key. Run `/status` in Claude to see which method is active. Remote Control works with subscription logins only.

## Remote Control

Remote Control makes the session available in a browser at claude.ai/code and in the Claude mobile app. Claude still runs in the container. The browser only displays and controls the session. It requires a subscription login and Claude Code v2.1.51 or later. On Team and Enterprise plans an admin must enable it.

Start it with the session:

```bash
./claude_in_docker_login.sh --remote-control
```

or type `/remote-control` in a running session. Claude shows a URL and a QR code. The session also appears by name in the session list at claude.ai/code. The container needs outbound internet access only. No port is published.

The first use asks for a one-time confirmation. Remote Control is unavailable when `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` is set.

## GPU

A GPU does not speed up Claude Code itself, since the model runs on Anthropic's servers. It speeds up the code Claude runs for you, such as PyTorch training or CUDA programs.

### Host setup (once)

1. Install the NVIDIA driver and the NVIDIA Container Toolkit for your distribution.
2. Configure the toolkit for rootless Docker:

   ```bash
   nvidia-ctk runtime configure --runtime=docker --config=$HOME/.config/docker/daemon.json
   systemctl --user restart docker
   sudo nvidia-ctk config --set nvidia-container-cli.no-cgroups --in-place
   ```

3. Test:

   ```bash
   docker run --rm --gpus all ubuntu nvidia-smi
   ```

### Start with GPUs

```bash
./claude_in_docker_stop.sh
CLAUDE_DOCKER_GPUS=all ./claude_in_docker_start.sh
```

Select single GPUs with `CLAUDE_DOCKER_GPUS='"device=0"'`. The start script runs `nvidia-smi -L` in the container and warns if the GPU is unreachable. With GPUs the container gets 8 GB of shared memory (`CLAUDE_DOCKER_SHM_SIZE`), which PyTorch DataLoader workers need.

The image has Python 3.12. PyTorch from pip brings its own CUDA libraries, and the toolkit adds the driver at runtime. Compiling CUDA code with `nvcc` needs an `nvidia/cuda:*-devel` base image in the `Dockerfile`.

Add a line such as "A CUDA GPU is available. Use it for training and inference." to `CLAUDE.md` in the workspace, so Claude writes GPU code by default.

## Configuration

Set these variables in the environment before running a script, or change the defaults in `claude_in_docker_config.sh`. Use the same values for all scripts.

| Variable | Default | Meaning |
|---|---|---|
| `CLAUDE_DOCKER_WORKSPACE` | `~/claude-workspace` | Host folder mounted as `/workspace`. |
| `CLAUDE_DOCKER_CONFIG` | `~/.claude` | Host folder for login, settings and history. |
| `CLAUDE_DOCKER_CONTAINER` | `claude-code-$USER` | Container name. |
| `CLAUDE_DOCKER_IMAGE` | `claude-code-sandbox` | Image name. |
| `CLAUDE_DOCKER_GPUS` | empty (no GPU) | `all` or `'"device=0,1"'`. |
| `CLAUDE_DOCKER_SHM_SIZE` | `8g` | Shared memory when GPUs are enabled. |

`~/.claude` is the same folder a Claude Code installed directly on the host uses, so both share login and settings. For a separate login, set `CLAUDE_DOCKER_CONFIG=~/.claude-docker`.

## Where data lives

| Data | Host location |
|---|---|
| Your project files | `~/claude-workspace` |
| Login, settings, `.claude.json`, conversation history | `~/.claude` |
| Git identity | `~/.gitconfig`, mounted read-only |

Everything else in the container is lost on `claude_in_docker_stop.sh`.

## Updating Claude Code

The auto-updater is disabled in the image. Rebuild to get the latest version:

```bash
./claude_in_docker_setup.sh --rebuild
./claude_in_docker_stop.sh
./claude_in_docker_start.sh
```

## Troubleshooting

**Permission denied on the Docker socket.** The shell uses the system Docker daemon. Run `source ~/.bashrc` or open a new terminal. `echo $DOCKER_HOST` shows `unix:///run/user/<uid>/docker.sock` when it is set correctly.

**Blank screen after login.** Resize the terminal or press `Ctrl+L` to redraw.

**Claude asks for login or trust again after every restart.** The configuration folder is missing or unwritable. Check that `~/.claude` exists and belongs to you.

**GPU warning at start.** Run the host test from [GPU](#gpu). If it fails, check the toolkit configuration and the `no-cgroups` setting. If it works but the container fails, try adding `--runtime=nvidia` to the `docker run` command.

**Container exits right away.** `docker logs claude-code-$USER` shows the reason.

## Security notes

- The container sees only the workspace, the configuration folder and `.gitconfig`. All other host files are outside its reach.
- The container has full outbound network access. Claude can download packages, call web services and push to any Git remote it has credentials for.
- Anything placed in the workspace, including secrets in `.env` files, is readable by Claude.
- The configuration folder holds your login token. Treat it like a password.

## Version control

Keep this folder in a private Git repository and clone it on every machine, so laptop and server run the same version.

```bash
git init
git add .
git commit -m "Claude Code in rootless Docker"
```
