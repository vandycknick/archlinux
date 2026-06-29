IMAGE ?= ghcr.io/vandycknick/archlinux
PLATFORM ?=
PLATFORM_FLAG := $(if $(PLATFORM),--platform $(PLATFORM))
CONTAINERFILE ?= Containerfile
OUTPUT ?= load
DIGEST_DIR ?= /tmp/digests
METADATA_FILE ?= $(abspath $(DIGEST_DIR)).metadata.json
VERSION ?=
CACHE_FROM ?=
CACHE_TO ?=
CACHE_FROM_FLAG := $(if $(CACHE_FROM),--cache-from $(CACHE_FROM))
CACHE_TO_FLAG := $(if $(CACHE_TO),--cache-to $(CACHE_TO))

ifeq ($(OUTPUT),load)
BUILD_OUTPUT := --load --tag $(IMAGE):latest
BUILD_METADATA :=
else ifeq ($(OUTPUT),registry)
BUILD_OUTPUT := --output type=image,name=$(IMAGE),push-by-digest=true,name-canonical=true,push=true
BUILD_METADATA := --metadata-file $(METADATA_FILE)
else
$(error unsupported OUTPUT: $(OUTPUT))
endif

BUILD_FLAGS = $(strip $(PLATFORM_FLAG) --file $(CONTAINERFILE) $(CACHE_FROM_FLAG) $(CACHE_TO_FLAG) $(BUILD_OUTPUT) $(BUILD_METADATA))

.PHONY: build publish

build:
	@test "$(OUTPUT)" != "registry" || test -n "$(PLATFORM)" || (echo "PLATFORM is required when OUTPUT=registry" >&2; exit 1)
	@if [ "$(OUTPUT)" = "registry" ]; then mkdir -p "$(DIGEST_DIR)"; fi
	@docker buildx build $(BUILD_FLAGS) .
	@if [ "$(OUTPUT)" = "registry" ]; then \
		digest=$$(jq -er '."containerimage.digest"' "$(METADATA_FILE)"); \
		touch "$(DIGEST_DIR)/$${digest#sha256:}"; \
	fi

publish:
	@test -n "$(VERSION)" || (echo "VERSION is required" >&2; exit 1)
	@test -d "$(DIGEST_DIR)" || (echo "DIGEST_DIR does not exist: $(DIGEST_DIR)" >&2; exit 1)
	@set -eu; \
	refs=; \
	for digest in "$(DIGEST_DIR)"/*; do \
		test -f "$$digest" || continue; \
		refs="$$refs $(IMAGE)@sha256:$${digest##*/}"; \
	done; \
	test -n "$$refs" || (echo "no digest files found in $(DIGEST_DIR)" >&2; exit 1); \
	docker buildx imagetools create \
		--tag $(IMAGE):$(VERSION) \
		--tag $(IMAGE):latest \
		$$refs
