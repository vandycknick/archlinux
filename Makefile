IMAGE ?= ghcr.io/vandycknick/archlinux
PLATFORM ?=
PLATFORM_FLAG := $(if $(PLATFORM),--platform $(PLATFORM))
PLATFORMS ?= linux/amd64,linux/arm64
CONTAINERFILE ?= Containerfile

.PHONY: build push publish

build:
	@docker buildx build $(PLATFORM_FLAG) \
		--load \
		--file $(CONTAINERFILE) \
		--tag $(IMAGE):latest .

push:
	@docker buildx build \
		--platform $(PLATFORMS) \
		--push \
		--file $(CONTAINERFILE) \
		--tag $(IMAGE):latest .

publish:
	@docker buildx imagetools create \
		--tag $(IMAGE):latest \
		$(IMAGE):latest-amd64 \
		$(IMAGE):latest-arm64
