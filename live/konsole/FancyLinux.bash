# Keep the live user's aliases, completions and shell options.
if [[ -r ~/.bashrc ]]; then
    source ~/.bashrc
fi

if [[ $- == *i* && $TERM != dumb ]]; then
    PROMPT_DIRTRIM=3
    PS1='\[\e]0;\u@\h  \w\a\]'
    PS1+='\[\e[1;34m\]\u\[\e[0;90m\]@\[\e[35m\]\h  \[\e[36m\]\w '
    PS1+='\[\e[1;31m\]›\[\e[0m\] '
fi
