# Security policy

glyphprint renders text and images into printer commands and does not open
network connections except through the optional `TcpTransport`, which you
create yourself.

If you find a vulnerability (for example input that crashes the renderer or
produces unbounded output), please report it privately through GitHub's
"Report a vulnerability" button on the Security tab of
https://github.com/sb-dor/glyphprint, not as a public issue. Include a
minimal receipt or input that reproduces it.
