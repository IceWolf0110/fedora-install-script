#!/bin/bash

set -e

# Enable automatic yes for dnf if -y/--yes is passed
DNF_OPTS=""
if [[ "$1" == "-y" || "$1" == "--yes" ]]; then
    DNF_OPTS="-y"
fi

dnf_install() {
    sudo dnf install $DNF_OPTS "$@"
}

ask_yes_no() {
    local prompt="$1"
    local default="${2:-Y}"
    local answer

    if [[ "$default" == "Y" ]]; then
        read -rp "$prompt [Y/n]: " answer
        answer=${answer:-Y}
    else
        read -rp "$prompt [y/N]: " answer
        answer=${answer:-N}
    fi

    [[ "$answer" =~ ^[Yy]$ ]]
}

echo "=============================="
echo " Fedora 44 GNOME Setup Script"
echo "=============================="

INSTALL_NVIDIA=false
INSTALL_TUNED_PPD=false

if ask_yes_no "Install NVIDIA driver (akmod-nvidia + CUDA + power management)?" "Y"; then
    INSTALL_NVIDIA=true
fi

if ask_yes_no "Use tuned-ppd instead of power-profiles-daemon?" "N"; then
    INSTALL_TUNED_PPD=true
fi

echo
echo "Configuring DNF..."

line1="fastestmirror=True"
line2="install_weak_deps=False"

grep -qxF "$line1" /etc/dnf/dnf.conf || \
    echo "$line1" | sudo tee -a /etc/dnf/dnf.conf >/dev/null

grep -qxF "$line2" /etc/dnf/dnf.conf || \
    echo "$line2" | sudo tee -a /etc/dnf/dnf.conf >/dev/null

echo "DNF configured."

echo
echo "Installing RPM Fusion..."

dnf_install "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm"
dnf_install "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm"

echo
echo "Updating system..."

sudo dnf update --refresh $DNF_OPTS

echo
echo "Installing required packages..."

PACKAGES=(
    git
    ffmpeg
    compat-ffmpeg4
    fastfetch

    pipewire-pulse
    pipewire-jack-audio-connection-kit

    network-manager-applet
    NetworkManager-wifi

    fcitx5
    fcitx5-unikey
    fcitx5-configtool
    fcitx5-gtk
    fcitx5-qt
    fcitx5-autostart
)

if $INSTALL_TUNED_PPD; then
    PACKAGES+=(tuned-ppd)
else
    PACKAGES+=(power-profiles-daemon)
fi

if $INSTALL_NVIDIA; then
    PACKAGES+=(
        akmod-nvidia
        xorg-x11-drv-nvidia-cuda
        xorg-x11-drv-nvidia-power
    )
fi

dnf_install "${PACKAGES[@]}"

if $INSTALL_NVIDIA; then
    echo
    echo "Building NVIDIA kernel module..."
    sudo akmods --force --rebuild

    echo "Regenerating initramfs..."
    sudo dracut --regenerate-all --force --verbose
fi

echo "Required packages installed."

echo
echo "Installing GNOME desktop..."

dnf_install \
    gnome-shell \
    gnome-tweaks \
    file-roller \
    firefox \
    unzip \
    tar \
    unrar \
    p7zip \
    nautilus \
    flatpak \
    gnome-software \
    gnome-control-center \
    gnome-system-monitor \
    gnome-text-editor \
    ptyxis

echo "GNOME installed."

echo
echo "Enabling Flathub..."

sudo flatpak remote-add --if-not-exists flathub \
    https://dl.flathub.org/repo/flathub.flatpakrepo

echo "Flathub enabled."

echo
echo "Setting graphical target..."

sudo systemctl set-default graphical.target

echo "Desktop mode enabled."

echo
echo "================================"
echo " Setup complete!"
echo " Reboot is recommended."
echo "================================"
