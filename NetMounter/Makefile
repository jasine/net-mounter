# Makefile for NetMounter

.PHONY: run build package dmg clean release

# Default target
all: run

# Run the application (Debug mode)
run:
	swift run

# Build the application (Release mode)
build:
	swift build -c release --arch arm64 --arch x86_64

# Package the application into an .app bundle
# Usage: make package [VERSION=x.y.z]
package: build
	chmod +x package_app.sh
	./package_app.sh $(VERSION)

# Create DMG for distribution
# Usage: make dmg [VERSION=x.y.z]
dmg: package
	@echo "Creating DMG..."
	@rm -rf dmg_temp NetMounter.dmg
	@mkdir -p dmg_temp
	@cp -r NetMounter.app dmg_temp/
	@ln -s /Applications dmg_temp/Applications
	@hdiutil create -volname "NetMounter" -srcfolder dmg_temp -ov -format UDZO NetMounter.dmg
	@rm -rf dmg_temp
	@echo "Done! Created NetMounter.dmg"

# Full release pipeline
# Usage: make release VERSION=x.y.z
release:
	@printf '%s\n' "$(VERSION)" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$$' || { echo "Error: VERSION must be X.Y.Z."; exit 1; }
	@if [ -z "$(VERSION)" ]; then echo "Usage: make release VERSION=x.y.z"; exit 1; fi
	@echo "==> Releasing NetMounter v$(VERSION)"
	@echo ""
	@# 1. Preflight checks
	@echo "--- Preflight checks ---"
	@if [ -n "$$(git status --porcelain)" ]; then echo "Error: working tree is dirty. Commit or stash first."; exit 1; fi
	@if git rev-parse "v$(VERSION)" >/dev/null 2>&1; then echo "Error: tag v$(VERSION) already exists."; exit 1; fi
	@if [ "$$(git symbolic-ref --short HEAD)" != "main" ]; then echo "Error: releases must run from main."; exit 1; fi
	@if [ -z "$$NETMOUNTER_SIGNING_IDENTITY" ]; then echo "Error: NETMOUNTER_SIGNING_IDENTITY is required. Example: Developer ID Application: Your Name (TEAMID)"; exit 1; fi
	@if [ -z "$$NETMOUNTER_NOTARY_PROFILE" ]; then echo "Error: NETMOUNTER_NOTARY_PROFILE is required. Example: NetMounterNotary"; exit 1; fi
	@if ! security find-identity -v -p codesigning | grep -F -- "$$NETMOUNTER_SIGNING_IDENTITY" >/dev/null; then echo "Error: signing identity not found in keychain: $$NETMOUNTER_SIGNING_IDENTITY"; exit 1; fi
	@echo "OK"
	@echo ""
	@# 2. Update version in package_app.sh (Info.plist source of truth)
	@echo "--- Updating versions ---"
	@sed -i '' 's/VERSION="$${1:-[^"]*}"/VERSION="$${1:-$(VERSION)}"/' package_app.sh
	@# 3. Update HTML and both localized website version strings
	@sed -i '' 's/v[0-9]*\.[0-9]*\.[0-9]* • macOS/v$(VERSION) • macOS/' ../docs/index.html ../docs/script.js
	@# 4. Update version in Casks/netmounter.rb (sha256 updated later)
	@sed -i '' 's/version "[^"]*"/version "$(VERSION)"/' ../Casks/netmounter.rb
	@echo "Updated: package_app.sh, docs/index.html, docs/script.js, Casks/netmounter.rb"
	@echo ""
	@# 5. Build and package the app
	@echo "--- Building ---"
	NETMOUNTER_SIGNING_IDENTITY="$(NETMOUNTER_SIGNING_IDENTITY)" $(MAKE) package VERSION=$(VERSION)
	@echo ""
	@# 6. Notarize the app, staple it, then build the DMG
	@echo "--- Notarizing and stapling ---"
	ditto -c -k --keepParent NetMounter.app NetMounter.app.zip
	xcrun notarytool submit NetMounter.app.zip --keychain-profile "$(NETMOUNTER_NOTARY_PROFILE)" --wait
	xcrun stapler staple NetMounter.app
	xcrun stapler validate NetMounter.app
	rm -rf dmg_temp NetMounter.dmg
	mkdir -p dmg_temp
	cp -R NetMounter.app dmg_temp/
	ln -s /Applications dmg_temp/Applications
	hdiutil create -volname "NetMounter" -srcfolder dmg_temp -ov -format UDZO NetMounter.dmg
	rm -rf dmg_temp NetMounter.app.zip
	@echo ""
	@# 7. Update Cask sha256
	@echo "--- Updating Cask sha256 ---"
	@SHA256=$$(shasum -a 256 NetMounter.dmg | cut -d' ' -f1) && \
	sed -i '' "s/sha256 \"[^\"]*\"/sha256 \"$$SHA256\"/" ../Casks/netmounter.rb && \
	echo "sha256: $$SHA256"
	@echo ""
	@# 8. Commit version bump
	@echo "--- Committing ---"
	@git add package_app.sh ../docs/index.html ../docs/script.js ../Casks/netmounter.rb
	@git commit -m "release: v$(VERSION)"
	@echo ""
	@# 9. Tag
	@echo "--- Tagging v$(VERSION) ---"
	@git tag "v$(VERSION)"
	@echo ""
	@# 10. Push
	@echo "--- Pushing ---"
	@git push origin main "v$(VERSION)"
	@echo ""
	@# 11. GitHub Release
	@echo "--- Creating GitHub Release ---"
	@PREV_TAG=$$(git tag --sort=-v:refname | sed -n '2p') && \
	CHANGES=$$(git log --pretty=format:"- %s" "$$PREV_TAG..v$(VERSION)" -- . ../docs ../Casks | grep -v "^- release:") && \
	gh release create "v$(VERSION)" NetMounter.dmg \
		--title "NetMounter v$(VERSION)" \
		--notes "$$(printf '## NetMounter v$(VERSION)\n\n### Changes\n'"$$CHANGES"'\n\n### Install via Homebrew\n```bash\nbrew tap jasine/tap\nbrew install --cask netmounter\n```')"
	@echo ""
	@# 12. Publish Sparkle appcast (docs/ is served by GitHub Pages on main)
	@echo "--- Updating Sparkle appcast ---"
	@SIGN_UPDATE=$$(find .build/artifacts -path "*Sparkle/bin/sign_update" | head -1) && \
	if [ -z "$$SIGN_UPDATE" ]; then echo "Error: sign_update not found under .build/artifacts."; exit 1; fi && \
	./scripts/update_appcast.sh "$(VERSION)" NetMounter.dmg "$$SIGN_UPDATE" && \
	git add ../docs/appcast.xml && \
	git commit -m "release: publish appcast entry for v$(VERSION)" && \
	git push origin main
	@echo ""
	@# 13. Update Homebrew tap
	@echo "--- Updating Homebrew tap ---"
	@CASK_CONTENT=$$(cat ../Casks/netmounter.rb) && \
	gh api repos/jasine/homebrew-tap/contents/Casks/netmounter.rb \
		--method PUT \
		-f message="Update netmounter to $(VERSION)" \
		-f content="$$(echo "$$CASK_CONTENT" | base64)" \
		-f sha="$$(gh api repos/jasine/homebrew-tap/contents/Casks/netmounter.rb -q '.sha')" \
		>/dev/null
	@echo ""
	@echo "==> Released NetMounter v$(VERSION)"

# Clean build artifacts
clean:
	swift package clean
	rm -rf .build
	rm -rf NetMounter.app
	rm -rf NetMounter.dmg
