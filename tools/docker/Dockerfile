# Test environment of the addon (tools/test.sh): Lua 5.1 (the game's), busted, luacov and luacheck; git lists
# the tracked files for tools/check_constitution.lua.
# Every version is fixed: the base image by its digest, the Debian packages by the archive of one day
# (snapshot.debian.org, "main" only: the day the base image names in its own apt sources) and by their
# version numbers, luacov by its commit. To take security fixes in: move the digest, the date and the
# versions together, then run tools/test.sh.
# debian:trixie-slim, 2026-11-23
FROM debian@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0 AS base
RUN rm /etc/apt/sources.list.d/debian.sources \
  && printf '%s\n' \
    'Types: deb' \
    'URIs: http://snapshot.debian.org/archive/debian/20261123T000000Z' \
    'Suites: trixie trixie-updates' \
    'Components: main' \
    'Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp' \
    'Check-Valid-Until: no' \
    '' \
    'Types: deb' \
    'URIs: http://snapshot.debian.org/archive/debian-security/20261123T000000Z' \
    'Suites: trixie-security' \
    'Components: main' \
    'Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp' \
    'Check-Valid-Until: no' \
    > /etc/apt/sources.list.d/snapshot.sources

# luacov has no Debian package: its official repository, at the commit of the tag v0.17.0 (git checks
# the content against that number). Pure Lua; only its HTML report, unused, needs another library.
FROM base AS luacov
RUN apt-get update \
  && apt-get install -y --no-install-recommends git=1:2.47.3-0+deb13u1 ca-certificates=20250419+deb13u1
RUN git init -q /luacov \
  && git -C /luacov fetch -q --depth 1 https://github.com/lunarmodules/luacov.git b1f9eae400da976b93edb7f94cf5d05f538a0655 \
  && git -C /luacov checkout -q FETCH_HEAD \
  && test "$(git -C /luacov rev-parse HEAD)" = b1f9eae400da976b93edb7f94cf5d05f538a0655

FROM base
RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    git=1:2.47.3-0+deb13u1 \
    lua5.1=5.1.5-11 \
    lua-argparse=0.7.1-2 \
    lua-busted=2.2.0-1 \
    lua-check=1.2.0-1 \
    lua-cliargs=3.0.2-1 \
    lua-dkjson=2.8-1 \
    lua-filesystem=1.8.0-3+b2 \
    lua-inifile=1.1-1 \
    lua-luassert=1.9.0-1 \
    lua-mediator=1.1.2-0-8 \
    lua-penlight=1.14.0-1 \
    lua-say=1.4.1-2 \
    lua-system=0.5.1-1 \
    lua-term=0.07-1+b1 \
    lua-yaml=6.2.8-2+b2 \
  && rm -rf /var/lib/apt/lists/*
COPY --from=luacov /luacov/src/luacov.lua /usr/local/share/lua/5.1/luacov.lua
COPY --from=luacov /luacov/src/luacov /usr/local/share/lua/5.1/luacov
COPY --from=luacov /luacov/src/bin/luacov /usr/local/bin/luacov
# No root (OWASP Docker Security Cheat Sheet, rule 2).
USER nobody
ENV HOME=/tmp
WORKDIR /work
