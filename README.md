- I first learned Linux from 90's,that time,I hadn't used Linux every day. 
- and from the year 2008, after my postgraduate, I have work on Linux every day as a fulltime programmer.
- I found that:Linux is a platform that can go with a programmer's long term crear.....
- after all,the bashrc is most useful for improve your work efficiency if you are working on Linux platform. 
- and this is basic.  Now to share it with you:)

- Have Fun :)


## Directory renamed to `shellrc` and Zsh support

This repository directory is now `~/shellrc` (previously `~/bashrc`). All internal references point to `shellrc`.

- Bash config: `karlzheng_config/.bashrc` / `karlzheng_config/mybashrc.sh` (install via `./install.sh`).
- Zsh config: `karlzheng_config/.zshrc` (sourced from `~/.zshrc`, installs via `./install.sh` or by adding `karlzheng_config/zshrc_prefix.txt` to `~/.zshrc`).
- Zsh ports of interactive functions/aliases/completions live in `karlzheng_config/*.zsh` (`myzshrc.zsh`, `mycommon.zsh`, `mypathfunctions.zsh`, `mycomplete.zsh`, `adb.bash_complete.zsh`).
- Bash scripts with `#!/bin/bash` continue to run under bash even when your login shell is zsh; run `chsh -s /bin/zsh` to make zsh your login shell.
