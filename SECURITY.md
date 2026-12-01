# Security Policy

ClickSound listens to your keyboard, so security reports are taken seriously.

## Supported versions

Only the [latest release](https://github.com/bananapie228/click-sound/releases/latest) gets security fixes.

## Reporting a vulnerability

Please don't open a public issue. Report it privately instead:
[Report a vulnerability](https://github.com/bananapie228/click-sound/security/advisories/new) (or the **Security** tab → **Report a vulnerability**).
Only the maintainer can see the report.

Include the macOS version, the ClickSound version, and the steps to reproduce.

ClickSound is maintained by one person. You'll get a reply within 7 days. Once a fix is released, the advisory is published with credit to you, unless you'd rather stay anonymous.

## Scope

In scope:

- anything that lets ClickSound or another program read, log or send keystrokes or typed text
- ways around the App Sandbox restrictions (network or file access)
- release integrity: a build or zip on the Releases page that wasn't signed with the project's certificate

Not in scope:

- the "can't verify the developer" warning on first launch: the app isn't notarized by Apple, as the README explains
- attacks that already require control of your Mac or your login keychain, for example someone with access to your "ClickSound Local Signing" key
