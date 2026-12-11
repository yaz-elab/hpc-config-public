#!/bin/bash
# POST INSTALL SCRIPT
# This script is executed after the deployment of the HPC configuration.

# install software
sudo yum install -y \
    environment-modules \
    htop \
    gnuplot

# Install additional dependencies for paraview support
sudo dnf install -y \
     xcb-util-cursor \
     libxcrypt-compat libxkbcommon \
     xcb-util xcb-util-image xcb-util-keysyms xcb-util-renderutil xcb-util-wm \
     mesa-libOSMesa mesa-libOSMesa-devel \
     libXcursor libXcursor-devel

# Add link to .modulesfiles
bash /fsx/software/.modulefiles/.setup/add-to-profile.d.sh

# Shared Jupyter kernels (moved here from the modulefiles' software-modules.sh,
# which ran sudo at every ec2-user login)
JUPYTER_ARCH=$([ "$(uname -m)" = aarch64 ] && echo arm64 || echo x86_64)
[ -L /usr/share/jupyter ] && sudo rm /usr/share/jupyter
[ -e /usr/share/jupyter ] || sudo ln -s /fsx/virtual-envs/$JUPYTER_ARCH/share/jupyter /usr/share/jupyter

# Add custom settings and tools
sudo ln -sf /fsx/.config/hpc-config/profile.d/*.sh /etc/profile.d/

# Setup cluster users. Newer hpc-config versions need the "head" mode (users, ssh
# keys, Slurm Prolog) and exit with a usage error without it; older ones take no
# argument. Once the hpc-config checkout is on the newer version, use just:
#   sudo bash /fsx/.config/hpc-config/users/user-setup.sh head
USER_SETUP=/fsx/.config/hpc-config/users/user-setup.sh
if grep -q '^ *head) ' "$USER_SETUP"; then
    sudo bash "$USER_SETUP" head
else
    sudo bash "$USER_SETUP"
fi


# Append to ec2-user's bashrc, once (skipped if this script runs again)
if ! sudo grep -q '^slurm_timer()' /home/ec2-user/.bashrc 2>/dev/null; then
sudo tee -a /home/ec2-user/.bashrc >/dev/null <<'EOF'

slurm_timer() {
    if [[ -n "$SLURM_JOB_END_TIME" && -n "$SLURM_JOB_START_TIME" ]]; then
        local t=$(( (SLURM_JOB_END_TIME - $(date +%s) + 30)/60 ))
        printf "(%dm) " "$t"
    fi
}
declare -F __fsx_tag >/dev/null || __fsx_tag() { :; }   # /fsx tag (hpc-config profile.d/commands.sh)
export PS1='$(slurm_timer)[${debian_chroot:+($debian_chroot)}\[\033[1;37m\]\u@\h\[\033[00m\] \[\033[1;90m\]\w\[\033[00m\]]$(__fsx_tag)\$ '

# Shortcuts (res, probes, prog, sq and their ...w versions, sgraphics, sinteractive) are in
# hpc-config profile.d/ (aliases.sh, commands.sh), loaded at login for all users

EOF
fi

