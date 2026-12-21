# Reporting a security issue

Please keep vulnerability details out of issues, pull requests and
workflow logs. If **Report a vulnerability** is available under
[Security](https://github.com/vygandas/fancylinux/security), use
[GitHub's private reporting form](https://docs.github.com/en/code-security/how-tos/report-and-fix-vulnerabilities/report-privately).
Otherwise, contact [the maintainer](https://github.com/vygandas) privately.
If you have no private channel, open an issue asking for one and leave
out all technical details.

Include the affected commit or ISO digest, edition, environment, impact
and the smallest steps needed to reproduce the problem in a disposable
guest. Use synthetic data. Omit credentials, private keys, personal
documents and complete disk images.

## Preview builds

Please identify whether the issue affects the current `main` branch or
an earlier preview. Pay particular attention to installer disk selection,
package verification, recovery, desktop permissions and agent access to files.

Use media from a trusted source. Check the ISO against its build record
before booting. The [installer's archive key](docs/packages.md#keep-media-signing-separate-from-release-signing)
is generated for that build. It authenticates packages within the image
but cannot establish who supplied the ISO. Keep Ubuntu security updates
enabled on installed systems.
