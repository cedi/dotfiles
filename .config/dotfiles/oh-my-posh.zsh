if [[ "$TERM_PROGRAM" == "Apple_Terminal" ]]; then
	# Do nothing for stupid Apple_Terminal because we want to keep it clean
elif command -v oh-my-posh >/dev/null 2>&1; then
	eval "$(oh-my-posh init zsh --config $OMP_CUSTOM/themes/tron-cedi.omp.json)"
fi

# # # # #
# enable transient prompt
#enable_poshtransientprompt
# enable posh-tooltips
#enable_poshtooltips
