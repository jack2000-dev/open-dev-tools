# Copy to https://github.com/jack2000-dev/homebrew-tap as: Casks/open-dev-tools.rb
cask "open-dev-tools" do
  arch arm: "arm64"

  version "1.0.0"
  # Replace with the .dmg SHA256 from dist/SHA256SUMS.txt after publishing the GitHub release
  sha256 :no_check

  url "https://github.com/jack2000-dev/open-dev-tools/releases/download/v#{version}/OpenDevTools-#{version}-#{arch}.dmg"
  name "Open Dev Tools"
  desc "Fast, offline-first native macOS developer utilities powered by Blood"
  homepage "https://github.com/jack2000-dev/open-dev-tools"

  depends_on macos: ">= :sequoia"

  app "OpenDevTools.app"
  binary "#{appdir}/OpenDevTools.app/Contents/MacOS/odt"

  zap trash: [
    "~/Library/Preferences/dev.opendevtools.app.plist",
    "~/Library/Saved Application State/dev.opendevtools.app.savedState",
  ]

  caveats <<~EOS
    If macOS Gatekeeper blocks the unsigned open-source build on first launch, run:
      xattr -dr com.apple.quarantine /Applications/OpenDevTools.app
  EOS
end
