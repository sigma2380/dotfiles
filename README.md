# One Line Init

Run once on a new machine, as the main (sudo) user:

    curl -fsSL https://raw.githubusercontent.com/sigma2380/dotfiles/master/init.sh | bash

Then each person logs in to Cinnamon and runs:

    /home/public/init-user.sh

To add a person or change someone's theme, wallpaper or pinned apps, edit `profiles.sh`.
Settings shared by everyone are in `common.dconf`.
