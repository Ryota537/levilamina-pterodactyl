# syntax=docker/dockerfile:1
FROM debian:stable-slim@sha256:99fc6d2a0882fcbcdc452948d2d54eab91faafc7db037df82425edcdcf950e1f AS base

ARG TARGETARCH
ARG LIP_VERSION=0.41.1
ARG LIP_SHA256=050e699482cbef6213bd80a3ae429688518f93ed5ad3381efb41bd974a0200e9

RUN test "${TARGETARCH}" = amd64 \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates libfontconfig1 libfreetype6 libgnutls30t64 libicu76 \
        libnss-wrapper locales-all tzdata util-linux xz-utils \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --gid 1000 container \
    && useradd --uid 1000 --gid 1000 --no-create-home --shell /bin/sh container

ADD --checksum=sha256:${LIP_SHA256} https://github.com/LiteLDev/lip/releases/download/v${LIP_VERSION}/lip-${LIP_VERSION}-linux-x64.tar.xz /tmp/lip.tar.xz
RUN mkdir /opt/lip \
    && tar -xJf /tmp/lip.tar.xz -C /opt/lip \
    && rm /tmp/lip.tar.xz \
    && ln -s /opt/lip/lip /usr/local/bin/lip \
    && lip --version

FROM base AS wine-build
COPY wine-bootstrap.toml /tmp/wine-bootstrap/lip.toml
RUN mkdir /tmp/wine-build-home /tmp/wine-workspace \
    && chown -R 1000:1000 /tmp/wine-build-home /tmp/wine-workspace
USER 1000:1000
ENV HOME=/tmp/wine-build-home XDG_DATA_HOME=/tmp/wine-build-home/data
WORKDIR /tmp/wine-workspace
# A local no-op Windows hook makes lip fetch and verify its own Wine.
RUN lip install /tmp/wine-bootstrap \
    && test -n "$(find -L "$XDG_DATA_HOME/lip/wine" -type f -name wine -executable -print -quit)" \
    && chmod -R a+rX "$XDG_DATA_HOME/lip/wine"

FROM base AS common
COPY --from=wine-build /tmp/wine-build-home/data/lip/wine/ /opt/lip-wine/
COPY --chmod=755 levi-exec levi-prepare /usr/local/bin/
ENV USER=container HOME=/home/container
ENV XDG_CONFIG_HOME=/home/container/.config \
    XDG_CACHE_HOME=/home/container/.cache \
    XDG_STATE_HOME=/home/container/.local/state

FROM common AS installer
COPY --chmod=755 levi-install /usr/local/bin/
RUN ln -s /mnt/server /home/container
USER 0:0

FROM common AS runtime
RUN install -d -o 1000 -g 1000 /home/container
WORKDIR /home/container
USER 1000:1000
STOPSIGNAL SIGTERM
ENTRYPOINT ["/usr/local/bin/levi-exec", "/bin/sh", "-ec", "exec /bin/sh -ec \"${STARTUP:-levi-prepare && exec lip run}\""]
