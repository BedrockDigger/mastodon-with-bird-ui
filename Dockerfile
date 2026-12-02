# syntax=docker/dockerfile:1

ARG MASTODON_IMAGE=ghcr.io/mastodon/mastodon:v5.0.0
ARG NODE_IMAGE=docker.io/node:26-trixie-slim

FROM --platform=$BUILDPLATFORM ${NODE_IMAGE} AS node

FROM --platform=$BUILDPLATFORM ${MASTODON_IMAGE} AS precompiler

ARG SET_DEFAULT=true
ARG INCLUDE_VARIATIONS=true

USER root
SHELL ["/bin/bash", "-o", "pipefail", "-o", "errexit", "-c"]

# Copy Node.js runtime matching upstream Mastodon's Dockerfile
COPY --from=node /usr/local/bin /usr/local/bin
COPY --from=node /usr/local/lib /usr/local/lib

# Integrate upstream Bird UI + 106-language locale enrichment + validate YAML
RUN --mount=type=bind,source=mastodon-bird-ui,target=/tmp/mastodon-bird-ui \
    --mount=type=bind,source=scripts/localize-themes.sh,target=/tmp/localize-themes.sh \
    UPSTREAM_FLAGS=""; \
    LOCALE_FLAGS=""; \
    if [ "$SET_DEFAULT" = "true" ]; then \
      UPSTREAM_FLAGS="$UPSTREAM_FLAGS --default"; \
      LOCALE_FLAGS="$LOCALE_FLAGS --default"; \
    else \
      LOCALE_FLAGS="$LOCALE_FLAGS --no-default"; \
    fi; \
    if [ "$INCLUDE_VARIATIONS" = "true" ]; then \
      UPSTREAM_FLAGS="$UPSTREAM_FLAGS --variations"; \
      LOCALE_FLAGS="$LOCALE_FLAGS --variations"; \
    else \
      LOCALE_FLAGS="$LOCALE_FLAGS --no-variations"; \
    fi; \
    bash /tmp/mastodon-bird-ui/scripts/install-to-mastodon.sh --path /opt/mastodon $UPSTREAM_FLAGS < /dev/null; \
    bash /tmp/localize-themes.sh --path /opt/mastodon $LOCALE_FLAGS; \
    ruby -ryaml -e ' \
      themes = YAML.load_file("/opt/mastodon/config/themes.yml"); \
      abort("Invalid themes.yml: missing default") unless themes.is_a?(Hash) && themes["default"]; \
      Dir.glob("/opt/mastodon/config/locales/*.yml").each { |f| YAML.load_file(f) }; \
      puts "Validated themes.yml (#{themes.keys.join(", ")}) and all locale YAML files." \
    '

# Install JS dependencies and precompile production assets (Vite + Rails) once on $BUILDPLATFORM
RUN \
  COREPACK_ENABLE_DOWNLOAD_PROMPT=0; \
  export COREPACK_ENABLE_DOWNLOAD_PROMPT; \
  rm -f /usr/local/bin/yarn*; \
  npm i -g corepack; \
  yarn workspaces focus --production @mastodon/mastodon; \
  rm -rf /opt/mastodon/public/packs/* /opt/mastodon/public/packs/.[!.]* /opt/mastodon/public/assets/*; \
  SECRET_KEY_BASE_DUMMY=1 bundle exec rails assets:precompile; \
  test -f /opt/mastodon/public/packs/.vite/manifest.json || test -f /opt/mastodon/public/packs/manifest.json; \
  rm -rf /opt/mastodon/tmp

# Final multi-arch stage: ZERO RUN instructions so amd64 & arm64 build natively on one runner without QEMU
FROM ${MASTODON_IMAGE}

COPY --from=precompiler --chown=mastodon:mastodon /opt/mastodon/app/javascript/styles /opt/mastodon/app/javascript/styles
COPY --from=precompiler --chown=mastodon:mastodon /opt/mastodon/config/themes.yml /opt/mastodon/config/themes.yml
COPY --from=precompiler --chown=mastodon:mastodon /opt/mastodon/config/locales /opt/mastodon/config/locales
COPY --from=precompiler --chown=mastodon:mastodon /opt/mastodon/public/packs /opt/mastodon/public/packs
COPY --from=precompiler --chown=mastodon:mastodon /opt/mastodon/public/assets /opt/mastodon/public/assets
