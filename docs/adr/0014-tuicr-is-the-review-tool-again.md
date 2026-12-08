# Tuicr is the review tool again

Status: accepted and implemented.

Tuicr replaces Hunk as the general review tool in `development`, superseding
the review-tool decision of [ADR 0005](0005-keep-machine-and-personal-selections-explicit.md).
Hunk's defaults-only integration existed because Hunk could not honor the
review-stack parity settings; dropping the managed configuration was a Hunk
limitation, not a verdict against the settings. Tuicr ships them natively, so
the managed `tuicr/config.toml` returns: the stylix palette, inline diffs with
helix-style relative numbers and scrolloff, a modal comment box, comments
stamped from the Git identity, and the issue/suggestion/nit/praise taxonomy
with the export intro.

The structural choices of the Hunk era survive the reversal: a single shared
popup-menu entry `r`, reached through `Prefix+o` in both Tmux and Herdr, with
no dedicated Tmux `Prefix+r` binding, and `cr` as a direct invocation. The
provider resolution changes: `home.tuicr` resolves its package from the
locked `llm-agents` input directly — the same resolution `home.herdr` uses —
instead of preferring `pkgs.llm-agents` when a host supplies the overlay, so
selecting it never depends on host overlays or cache settings. Hunk is
retired; existing occupant-created review data is not migrated or deleted.
