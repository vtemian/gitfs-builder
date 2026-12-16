include VERSIONS

SHELL := /bin/bash
.SHELLFLAGS := -euo pipefail -c
TARGET ?= $(CURDIR)/build
SERIES ?= noble
REVISION ?= 1
UBUNTU_jammy := 22.04
UBUNTU_noble := 24.04
UBUNTU_resolute := 26.04
UBUNTU := $(UBUNTU_$(SERIES))
VERSION := $(GITFS_VERSION)-1~ppa$(REVISION)~ubuntu$(UBUNTU)
NAME := gitfs-$(GITFS_VERSION)
ORIG := gitfs_$(GITFS_VERSION).orig.tar.xz
SOURCE := $(TARGET)/upstream/$(NAME)
OUTPUT := $(TARGET)/$(SERIES)
PACKAGE := $(OUTPUT)/$(NAME)
CARGO ?= cargo-$(RUST_VERSION)
RUSTC ?= rustc-$(RUST_VERSION)
CRATE_INFO := .packages[] | select(.source != null) | [(.name + "-" + .version), (.authors | join(", ")), (.license // .license_file // "See accompanying notices")] | @tsv

.PHONY: build orig source binary verify check clean
build: verify

check:
	@test -n "$(UBUNTU)" || { echo "Unsupported series: $(SERIES)" >&2; exit 1; }
	@[[ "$(REVISION)" =~ ^[0-9]+([.][0-9]+)*$$ ]]
	@[[ "$(GITFS_COMMIT)" =~ ^[0-9a-f]{40}$$ ]]

# Produce one immutable upstream tarball for all series and architectures.
orig: check
	mkdir -p "$(TARGET)"
	mkdir "$(TARGET)/upstream" "$(SOURCE)"
	git init -q "$(TARGET)/checkout"
	git -C "$(TARGET)/checkout" fetch --no-tags --depth=1 "$(GITFS_REPO)" "$(GITFS_COMMIT)"
	test "$$(git -C "$(TARGET)/checkout" rev-parse FETCH_HEAD)" = "$(GITFS_COMMIT)"
	git -C "$(TARGET)/checkout" archive FETCH_HEAD | tar -xf - -C "$(SOURCE)"
	cd "$(SOURCE)" && grep -Fx 'version = "$(GITFS_VERSION)"' Cargo.toml
	cd "$(SOURCE)" && mkdir -p .cargo && $(CARGO) vendor --locked --versioned-dirs vendor > .cargo/config.toml
	cd "$(SOURCE)" && $(CARGO) metadata --frozen --format-version 1 > /dev/null
	epoch=$$(git -C "$(TARGET)/checkout" log -1 --format=%ct FETCH_HEAD); \
	tar --sort=name --mtime="@$$epoch" --owner=0 --group=0 --numeric-owner \
	  -C "$(TARGET)/upstream" -cJf "$(TARGET)/$(ORIG)" "$(NAME)"
	cd "$(TARGET)" && sha256sum "$(ORIG)" > "$(ORIG).sha256"

$(TARGET)/$(ORIG):
	$(MAKE) orig

source: check $(TARGET)/$(ORIG)
	cd "$(TARGET)" && sha256sum -c "$(ORIG).sha256"
	mkdir "$(OUTPUT)"
	cp "$(TARGET)/$(ORIG)" "$(OUTPUT)/"
	tar -xJf "$(OUTPUT)/$(ORIG)" -C "$(OUTPUT)"
	cp -R debian-gitfs "$(PACKAGE)/debian"
	$(RUSTC) --edition 2024 vendor-notices.rs -o "$(OUTPUT)/vendor-notices"
	cd "$(PACKAGE)" && RUSTC=$(RUSTC) $(CARGO) metadata --frozen --format-version 1 | \
	  jq -r '$(CRATE_INFO)' | ../vendor-notices >> debian/copyright
	sed -i 's/@RUST_VERSION@/$(RUST_VERSION)/g' "$(PACKAGE)"/debian/{control,rules}
	cd "$(PACKAGE)" && DEBFULLNAME="Vlad Temian" DEBEMAIL="vladtemian@gmail.com" \
	  dch --newversion "$(VERSION)" --distribution "$(SERIES)" --force-distribution \
	  "Build GitFS $(GITFS_VERSION) from $(GITFS_COMMIT) with locked Rust dependencies."
	cd "$(PACKAGE)" && test "$$(dpkg-parsechangelog -S Distribution)" = "$(SERIES)"
	cd "$(PACKAGE)" && test "$$(dpkg-parsechangelog -S Version)" = "$(VERSION)"
	cd "$(PACKAGE)" && dpkg-buildpackage -us -uc -S -sa

# Rebuild from the actual source upload, with no crates.io access.
binary: source
	cd "$(OUTPUT)" && dpkg-source -x gitfs_*.dsc rebuild
	cd "$(OUTPUT)/rebuild" && dpkg-buildpackage -us -uc -b

verify: binary
	cd "$(OUTPUT)"; deb="gitfs_$(VERSION)_$$(dpkg --print-architecture).deb"; \
	test "$$(dpkg-deb -f "$$deb" Version)" = "$(VERSION)"; \
	for dep in fuse3 git git-lfs; do \
	  dpkg-deb -f "$$deb" Depends | tr ',' '\n' | awk '{print $$1}' | grep -Fx "$$dep"; \
	done; \
	dpkg-deb -x "$$deb" smoke; \
	grep -q '^Files: vendor/libgit2-sys-' smoke/usr/share/doc/gitfs/copyright; \
	grep -q '^Files: vendor/anyhow-' smoke/usr/share/doc/gitfs/copyright; \
	test "$$(smoke/usr/bin/gitfs --version)" = "gitfs $(GITFS_VERSION)"; \
	smoke/usr/bin/gitfs --help >/dev/null

clean:
	@test -n "$(TARGET)" && test "$(abspath $(TARGET))" != / && test "$(abspath $(TARGET))" != "$(CURDIR)"
	rm -rf -- "$(TARGET)/checkout" "$(TARGET)/upstream" "$(TARGET)/$(ORIG)" "$(TARGET)/$(ORIG).sha256" \
	  "$(TARGET)/jammy" "$(TARGET)/noble" "$(TARGET)/resolute"
