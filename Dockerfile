# syntax=docker/dockerfile:1
FROM debian:stable-slim@sha256:99fc6d2a0882fcbcdc452948d2d54eab91faafc7db037df82425edcdcf950e1f

ARG TARGETARCH
ARG LIP_VERSION=0.41.1
ARG LIP_SHA256=050e699482cbef6213bd80a3ae429688518f93ed5ad3381efb41bd974a0200e9

RUN test "${TARGETARCH}" = amd64 \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates libfontconfig1 libfreetype6 libgnutls30t64 libicu76 \
        libnss-wrapper locales-all tzdata xz-utils \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --gid 1000 container \
    && useradd --uid 1000 --gid 1000 --create-home --shell /bin/sh container

ADD --checksum=sha256:${LIP_SHA256} https://github.com/LiteLDev/lip/releases/download/v${LIP_VERSION}/lip-${LIP_VERSION}-linux-x64.tar.xz /tmp/lip.tar.xz
RUN mkdir /opt/lip \
    && tar -xJf /tmp/lip.tar.xz -C /opt/lip \
    && rm /tmp/lip.tar.xz \
    && ln -s /opt/lip/lip /usr/local/bin/lip \
    && lip --version

COPY --chmod=755 entrypoint.sh /usr/local/bin/entrypoint.sh
ENV USER=container HOME=/home/container
ENV XDG_CONFIG_HOME=/home/container/.config \
    XDG_DATA_HOME=/home/container/.local/share \
    XDG_CACHE_HOME=/home/container/.cache
WORKDIR /home/container
USER 1000:1000
STOPSIGNAL SIGTERM
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
