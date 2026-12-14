#!/bin/bash
set -euo pipefail
python3 scripts/listing.py
xcrun swiftc -swift-version 6 -module-cache-path build/SwiftCache Shared/Query.swift Shared/Resolve.swift Store/Dashboard.swift Marketing/Render.swift -o build/render
build/render "$@"
python3 scripts/artwork_manifest.py --update "$@"
