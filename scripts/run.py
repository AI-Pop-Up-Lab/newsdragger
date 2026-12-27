"""Run NewsDragger from an installed checkout."""

from newsdragger.cli import main

# Importing this file should never start a download. When invoked directly,
# pass the collector’s exit code to the shell just like the installed command.
if __name__ == "__main__":
    raise SystemExit(main())
