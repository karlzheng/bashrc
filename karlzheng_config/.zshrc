# zsh entry for karlzheng's shell config (sourced from ~/.zshrc)

if [ -f ~/shellrc/karlzheng_config/myzshrc.zsh ];then
    source ~/shellrc/karlzheng_config/myzshrc.zsh
fi

# Environment and PATH parity with ~/.bashrc (guarded against duplicate PATH entries)
add_path_once() {
    case ":${PATH}:" in
        *":$1:"*) ;;
        *) export PATH="$PATH:$1" ;;
    esac
}
prepend_path_once() {
    case ":${PATH}:" in
        *":$1:"*) ;;
        *) export PATH="$1:$PATH" ;;
    esac
}

if [ -f "$HOME/.cargo/env" ];then
    prepend_path_once "$HOME/.cargo/bin"
    . "$HOME/.cargo/env"
fi
add_path_once "$HOME/.local/bin"
add_path_once "/Users/karlzheng/.local/bin"
prepend_path_once "/Users/karlzheng/.icode/bin"
prepend_path_once "/Users/karlzheng/.kimi-code/bin"
add_path_once "/Applications/Parallels Desktop.app/Contents/MacOS/"

export NVM_DIR="$HOME/.nvm"
if [ -s "$NVM_DIR/nvm.sh" ];then
    nvm() {
        unfunction nvm
        . "$NVM_DIR/nvm.sh"
        if [ -s "$NVM_DIR/bash_completion" ] && (( ${+functions[complete]} ));then
            source "$NVM_DIR/bash_completion"
        fi
        nvm "$@"
    }
    _nvm_def=$(cat "$NVM_DIR/alias/default" 2>/dev/null)
    if [ -n "$_nvm_def" ];then
        _nvm_bin=$(ls -d "$NVM_DIR"/versions/node/v${_nvm_def#v}*/bin 2>/dev/null | sort -V | tail -1)
    fi
    if [ -z "$_nvm_bin" ];then
        _nvm_bin=$(ls -d "$NVM_DIR"/versions/node/v*/bin 2>/dev/null | sort -V | tail -1)
    fi
    if [ -n "$_nvm_bin" ];then
        _nvm_path=":${PATH}:"
        _nvm_path="${_nvm_path//:${_nvm_bin}:/:}"
        _nvm_path="${_nvm_path#:}"
        export PATH="${_nvm_bin}:${_nvm_path%:}"
        unset _nvm_path
    fi
    unset _nvm_def _nvm_bin
fi

export PICO_SDK_PATH=${PICO_SDK_PATH:-$HOME/src/study/mcu/pico-sdk}
add_path_once "$HOME/src/study/mcu/arm-gnu-toolchain-15.2.rel1-darwin-arm64-arm-none-eabi/bin"

# macOS 27 beta: pin Apple-toolchain builds to newest Xcode SDK unless SDKROOT already set
if [ -z "$SDKROOT" ]; then
  _xcode_sdk=$(ls -d /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX*.sdk 2>/dev/null | sort -V | tail -1)
  [ -n "$_xcode_sdk" ] && export SDKROOT="$_xcode_sdk"
  unset _xcode_sdk
fi

unset -f add_path_once prepend_path_once
