# syntax=docker/dockerfile:1.7

FROM --platform=$BUILDPLATFORM alpine:3.22 AS rootfs

ARG TARGETARCH

RUN apk add --no-cache ca-certificates curl gnupg tar zstd

RUN set -eux; \
    case "${TARGETARCH}" in \
      amd64) \
        rootfs_url="https://geo.mirror.pkgbuild.com/iso/latest/archlinux-bootstrap-x86_64.tar.zst"; \
        key="3E80CA1A8B89F69CBA57D98A76A5EF9054449A5C"; \
        tar_compression="--zstd"; \
        strip_components="1" \
        ;; \
      arm64) \
        rootfs_url="http://os.archlinuxarm.org/os/ArchLinuxARM-aarch64-latest.tar.gz"; \
        key="68B3537F39A313B3E574D06777193F152BDBE6A6"; \
        tar_compression="--gzip"; \
        strip_components="0" \
        ;; \
      *) \
        echo "unsupported TARGETARCH: ${TARGETARCH}" >&2; \
        exit 1 \
        ;; \
    esac; \
    curl -fsSLo /tmp/rootfs.tar "${rootfs_url}"; \
    curl -fsSLo /tmp/rootfs.tar.sig "${rootfs_url}.sig"; \
    export GNUPGHOME="$(mktemp -d)"; \
    gpg --batch --keyserver hkps://keyserver.ubuntu.com --recv-keys "${key}"; \
    gpg --batch --verify /tmp/rootfs.tar.sig /tmp/rootfs.tar; \
    mkdir -p /bootstrap; \
    tar ${tar_compression} \
      --extract \
      --preserve-permissions \
      --file /tmp/rootfs.tar \
      --numeric-owner \
      --directory /bootstrap \
      --strip-components="${strip_components}" \
      --exclude='./dev/*' \
      --exclude='dev/*' \
      --exclude='root.x86_64/dev/*'; \
    if [ "${TARGETARCH}" = "amd64" ]; then \
      printf '%s\n' 'Server = https://geo.mirror.pkgbuild.com/$repo/os/$arch' > /bootstrap/etc/pacman.d/mirrorlist; \
    fi; \
    rm -rf "${GNUPGHOME}" /tmp/rootfs.tar /tmp/rootfs.tar.sig

FROM scratch AS bootstrap

COPY --from=rootfs /bootstrap/ /

FROM bootstrap AS builder

ARG TARGETARCH

WORKDIR /archlinux

COPY pacstrap-docker /archlinux/pacstrap-docker
COPY pacman-container.conf /archlinux/pacman-container.conf

RUN chmod +x /archlinux/pacstrap-docker

RUN mkdir -p /archlinux/rootfs

RUN --mount=type=cache,sharing=locked,target=/var/cache/pacman/pkg \
    set -eux; \
    case "${TARGETARCH}" in \
      amd64) \
        keyring_package="archlinux-keyring"; \
        keyring_name="archlinux" \
        ;; \
      arm64) \
        keyring_package="archlinuxarm-keyring"; \
        keyring_name="archlinuxarm" \
        ;; \
      *) \
        echo "unsupported TARGETARCH: ${TARGETARCH}" >&2; \
        exit 1 \
        ;; \
    esac; \
    PACMAN_KEYRING_NAME="${keyring_name}" \
      PACMAN_EXTRA_CONFIG=/archlinux/pacman-container.conf \
      /archlinux/pacstrap-docker /archlinux/rootfs \
        "${keyring_package}" \
        bash \
        ca-certificates \
        coreutils \
        filesystem \
        glibc \
        gzip \
        pacman \
        sed \
        ed; \
    if [ "${TARGETARCH}" = "amd64" ]; then \
      printf '%s\n' 'Server = https://geo.mirror.pkgbuild.com/$repo/os/$arch' > /archlinux/rootfs/etc/pacman.d/mirrorlist; \
    fi

# Materialize package users, then remove state that should not be distributed.
RUN set -eux; \
    systemd-sysusers --root=/archlinux/rootfs; \
    rm -rf \
      /archlinux/rootfs/etc/pacman.d/gnupg/openpgp-revocs.d/* \
      /archlinux/rootfs/etc/pacman.d/gnupg/private-keys-v1.d/* \
      /archlinux/rootfs/root/* \
      /archlinux/rootfs/tmp/* \
      /archlinux/rootfs/var/cache/pacman/pkg/* \
      /archlinux/rootfs/var/lib/pacman/sync/* \
      /archlinux/rootfs/var/tmp/*; \
    : > /archlinux/rootfs/etc/machine-id; \
    rm -f \
      /archlinux/rootfs/var/log/pacman.log

FROM scratch

COPY --from=builder /archlinux/rootfs/ /

ENV LANG=C.UTF-8

# Package hooks may not execute correctly during cross-architecture installation.
RUN trust extract-compat && ldconfig

CMD ["/usr/bin/bash"]
