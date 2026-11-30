# Browser version of the game (built files)

This branch is the website that GitHub Pages serves. It holds only the finished
browser build, not the source code. Do not edit these files by hand.

- Play: https://hci-cd2.github.io/HCI-games_that_feel_you_CD2/?condition=C
- Test version (shows the face readout in the corner): https://hci-cd2.github.io/HCI-games_that_feel_you_CD2/debug/?condition=C
- `condition` can be A (buttons only), B (hidden sensing) or C (open sensing).

Built from the `intro-scenes` branch, commit 9f00f41 (28 Nov 2026), with Godot 4.7.2
and `tools/build_web.sh`. The top folder is the release build, `debug/` is the debug build.
To update the site, build again from the game's source and replace these files.
