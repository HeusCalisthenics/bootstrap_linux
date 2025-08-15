h



set -euo pipefail

trap 'echo "❌ Error on line $LINENO"' ERR



INSTALL_DOCKER=false



# ─────────────────────────────────────────────────────────────

# Parse arguments

# ─────────────────────────────────────────────────────────────

for arg in "$@"; do

  case $arg in

    --with-docker)

      INSTALL_DOCKER=true

      shift

      ;;

    --help|-h)

      echo "Usage: $0 [--with-docker]"

      echo "  --with-docker   Install Docker along with base tools"

      exit 0

      ;;

  esac

done



# ─────────────────────────────────────────────────────────────

# Helper: install packages only if missing

# ─────────────────────────────────────────────────────────────

install_if_missing() {

  for pkg in "$@"; do

    if ! dpkg -s "$pkg" >/dev/null 2>&1; then

      echo "📦 Installing $pkg..."

      sudo apt install -y "$pkg"

    else

      echo "✅ $pkg already installed"

    fi

  done

}



# ─────────────────────────────────────────────────────────────

echo "🔄 Updating system..."

sudo apt update && sudo apt upgrade -y



# ─────────────────────────────────────────────────────────────

echo "📦 Installing core CLI tools and dependencies for Neovim kickstart..."



CORE_PACKAGES=(

  git curl unzip wget build-essential

  tmux htop

  python3 python3-venv

  ca-certificates gnupg lsb-release

  software-properties-common

  bat fd-find ripgrep fzf openssh-client

  zsh make gcc xclip fonts-noto-color-emoji

)



install_if_missing "${CORE_PACKAGES[@]}"


# ─────────────────────────────────────────────

# Install Neovim v0.11.3 (AppImage)

# ─────────────────────────────────────────────

echo "🎯 Installing Neovim v0.11.3..."





# Download v0.11.3 AppImage

NEOVIM_VERSION="v0.11.3"

NEOVIM_APPIMAGE="nvim-linux-x86_64.appimage"

curl -Lo "$NEOVIM_APPIMAGE" "https://github.com/neovim/neovim/releases/download/$NEOVIM_VERSION/$NEOVIM_APPIMAGE"



sudo chmod u+x "$NEOVIM_APPIMAGE"

sudo mv "$NEOVIM_APPIMAGE" /usr/local/bin/nvim



# Verify installation

nvim --version | head -n 2

echo "✅ Neovim v0.11.3 installed"



# ─────────────────────────────────────────────────────────────

echo "🔗 Setting up aliases for bat and fd..."

mkdir -p "$HOME/.local/bin"

if command -v batcat >/dev/null 2>&1; then ln -sf "$(command -v batcat)" "$HOME/.local/bin/bat"; fi

if command -v fdfind  >/dev/null 2>&1; then ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd"; fi

for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do

  if [ -f "$rc" ] && ! grep -q 'export PATH="$HOME/.local/bin:$PATH"' "$rc"; then

    echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$rc"

  fi

done



# ─────────────────────────────────────────────────────────────

echo "🧪 Installing uv (Python package manager)..."

if ! command -v uv >/dev/null 2>&1; then

  curl -Ls https://astral.sh/uv/install.sh | bash

fi

for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do

  if [ -f "$rc" ] && ! grep -q 'export PATH="$HOME/.cargo/bin:$PATH"' "$rc"; then

    echo 'export PATH="$HOME/.cargo/bin:$PATH"' >> "$rc"

  fi

done



# ─────────────────────────────────────────────────────────────

if [ "$INSTALL_DOCKER" = true ]; then

  echo "🐳 Installing Docker (native WSL/Linux)..."

  if grep -qEi "(Microsoft|WSL)" /proc/version && ! pidof systemd >/dev/null 2>&1; then

    echo "⚠️ systemd not detected in WSL — Docker may not run unless systemd is enabled."

  fi



  sudo mkdir -m 0755 -p /etc/apt/keyrings

  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg



  sudo tee /etc/apt/sources.list.d/docker.list >/dev/null <<EOF

deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable

EOF



  sudo apt update

  install_if_missing docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin



  sudo usermod -aG docker "$USER"

  echo "⚠️ Run 'newgrp docker' or restart your terminal to activate Docker group permissions."

else

  echo "🐳 Skipping Docker installation (use --with-docker to enable it)."

fi



# ─────────────────────────────────────────────────────────────

echo "🎛 Installing Starship prompt..."

if ! command -v starship >/dev/null 2>&1; then

  curl -sS https://starship.rs/install.sh | sh -s -- -y

fi

if [ -f "$HOME/.zshrc" ] && ! grep -q 'eval "$(starship init zsh)"' "$HOME/.zshrc"; then

  echo 'eval "$(starship init zsh)"' >> "$HOME/.zshrc"

fi



mkdir -p "$HOME/.config"

cat > "$HOME/.config/starship.toml" <<'EOF'

format = "$time $username@${hostname} $directory $git_branch $git_status $character"



[time]

disabled = false

format = "🕒 [$time]($style) "

time_format = "%H:%M:%S"

style = "bold yellow"



[character]

success_symbol = "[➜](green)"

error_symbol = "[✗](red)"

EOF



# ─────────────────────────────────────────────────────────────

echo "🎨 Installing Oh My Zsh..."

if [ ! -d "$HOME/.oh-my-zsh" ]; then

  RUNZSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"

fi

if [ -f "$HOME/.zshrc" ]; then

  sed -i 's|^ZSH_THEME=.*|ZSH_THEME="powerlevel10k/powerlevel10k"|' "$HOME/.zshrc"

  sed -i 's|^plugins=.*|plugins=(git sudo z)|' "$HOME/.zshrc"

fi



# ─────────────────────────────────────────────────────────────

echo "🔐 Setting up SSH key if not present..."

if [ ! -f "$HOME/.ssh/id_ed25519" ]; then

  mkdir -p "$HOME/.ssh"

  ssh-keygen -t ed25519 -C "$USER@$(hostname)" -f "$HOME/.ssh/id_ed25519" -N ""

  echo "✅ SSH key created!"

  echo "📋 Public key below — add it to GitHub:"

  cat "$HOME/.ssh/id_ed25519.pub"

else

  echo "✅ SSH key already exists at ~/.ssh/id_ed25519"

fi



# ─────────────────────────────────────────────────────────────

echo "🌀 Setting Zsh as the default shell..."

if grep -qEi "(Microsoft|WSL)" /proc/version; then

  echo "⚠️ WSL detected — you may need to set Zsh as default manually."

fi

chsh -s "$(command -v zsh)" || echo "⚠️ Could not change shell automatically."

# ────────────────────────────────────────────
# Install Neovim Kickstart config
# ─────────────────────────────────────────────
echo "🎯 Installing Neovim Kickstart config..."
if [ ! -d "$HOME/.config/nvim" ]; then
    git clone https://github.com/HeusCalisthenics/kickstart.nvim.git "$HOME/.config/nvim"
    echo "✅ Neovim Kickstart installed!"
else
    echo "✅ Neovim Kickstart already installed, skipping."
fi


# ─────────────────────────────────────────────────────────────

echo "🎉 Bootstrap complete!"

echo "⚠️ Restart your terminal to start using Zsh and Docker group permissions if installed."

