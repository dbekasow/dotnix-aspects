# Stylix is cross-cutting theming, not Desktop

Status: accepted and implemented.

Stylix themes headless terminal targets (base16 schemes, fonts, polarity) and its graphical contributions (cursor, icons) stay inert without desktop targets, so the feature registers with the base Home import instead of the Desktop import. A Desktop feature requires a graphical session; theming does not. Home consumers therefore carry the stylix and NUR input declarations in their reachable lock graphs even when they select no theming — the accepted trade-off of the [ADR 0011](0011-import-public-modules-from-the-source-input.md) import contract, because the alternative, a separate `stylix` named import, adds an import-list knob for a baseline capability without removing any lock node. Consumers importing only `system` (no Home Manager) stay free of both inputs; consumers that also import Desktop merge the duplicate NUR declaration identically.

Registration moves with the file; selections are unchanged. `host.stylix` and `home.stylix` keep their names, and the Desktop `graphical` profile keeps selecting them.
