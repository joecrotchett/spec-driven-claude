#!/bin/bash
# iOS quality checks: build (zero warnings), SwiftFormat lint, and all tests.
# Supports both Tuist-managed and standard Xcode projects.
#
# Tuist detection: if a Tuist.swift or Project.swift (with Tuist imports) exists,
# uses `tuist build` / `tuist test`. Otherwise falls back to xcodebuild.

set -o pipefail

PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(pwd)}"
DESTINATION="platform=iOS Simulator,name=iPhone 16e"
USE_TUIST=false

# --- Detect project type: Tuist vs standard Xcode ---
if [ -f "$PROJECT_DIR/Tuist.swift" ] || [ -f "$PROJECT_DIR/Tuist/Config.swift" ]; then
    USE_TUIST=true
fi

if [ "$USE_TUIST" = true ]; then
    # Tuist project — use tuist commands
    PROJECT_NAME="Tuist project"

    # Ensure mise/tuist are available.
    # Try multiple paths: mise shims, mise activate, Homebrew, global install.
    if ! command -v tuist &>/dev/null; then
        # Try mise shims path
        if [ -d "$HOME/.local/share/mise/shims" ]; then
            export PATH="$HOME/.local/share/mise/shims:$PATH"
        fi
        # Try mise activate
        if command -v mise &>/dev/null; then
            eval "$(mise activate bash 2>/dev/null)"
        fi
        # Try Homebrew mise
        if ! command -v tuist &>/dev/null && [ -x "/opt/homebrew/bin/mise" ]; then
            eval "$(/opt/homebrew/bin/mise activate bash 2>/dev/null)"
        fi
    fi

    if ! command -v tuist &>/dev/null; then
        echo "tuist not found." >&2
        echo "Install mise (https://mise.jdx.dev/) then run: mise install" >&2
        echo "Or install tuist directly: curl -Ls https://install.tuist.io | bash" >&2
        exit 1
    fi

    # Ensure dependencies are fetched and workspace is generated
    WORKSPACE=$(find "$PROJECT_DIR" -maxdepth 1 -name "*.xcworkspace" -print -quit 2>/dev/null)
    if [ -z "$WORKSPACE" ]; then
        echo "No .xcworkspace found — running tuist install + tuist generate..."
        (cd "$PROJECT_DIR" && tuist install 2>&1)
        (cd "$PROJECT_DIR" && tuist generate --no-open 2>&1)
        GEN_EXIT=$?
        if [ $GEN_EXIT -ne 0 ]; then
            echo "tuist generate failed" >&2
            exit 1
        fi
    fi

    # Derive project name from workspace or Project.swift
    WORKSPACE=$(find "$PROJECT_DIR" -maxdepth 1 -name "*.xcworkspace" -print -quit 2>/dev/null)
    if [ -n "$WORKSPACE" ]; then
        PROJECT_NAME=$(basename "$WORKSPACE" .xcworkspace)
    fi

    # For SwiftFormat, lint all Swift source directories (Tuist multi-module layout)
    FORMAT_DIRS=()
    for dir in "$PROJECT_DIR/App" "$PROJECT_DIR/Features" "$PROJECT_DIR/Capabilities" "$PROJECT_DIR/Foundation"; do
        [ -d "$dir" ] && FORMAT_DIRS+=("$dir")
    done
    # Fallback: lint the whole project dir if no standard dirs found
    if [ ${#FORMAT_DIRS[@]} -eq 0 ]; then
        FORMAT_DIRS=("$PROJECT_DIR")
    fi
else
    # Standard Xcode project — auto-detect .xcodeproj
    PROJECT=$(find "$PROJECT_DIR" -maxdepth 1 -name "*.xcodeproj" -print -quit 2>/dev/null)
    if [ -z "$PROJECT" ]; then
        echo "No .xcodeproj or Tuist.swift found in $PROJECT_DIR" >&2
        exit 1
    fi

    PROJECT_NAME=$(basename "$PROJECT" .xcodeproj)
    SCHEME=$(xcodebuild -list -project "$PROJECT" 2>/dev/null | awk '/Schemes:/{found=1; next} found && NF{print; exit}' | xargs)
    if [ -z "$SCHEME" ]; then
        SCHEME="$PROJECT_NAME"
    fi

    # For SwiftFormat, find the main source directory
    SOURCE_DIR="$PROJECT_DIR/$PROJECT_NAME"
    if [ ! -d "$SOURCE_DIR" ]; then
        SOURCE_DIR="$PROJECT_DIR"
    fi
    FORMAT_DIRS=("$SOURCE_DIR")
fi

REPORT=""
PASSED=0
FAILED=0

echo "Running iOS quality checks..."
if [ "$USE_TUIST" = true ]; then
    echo "Project: $PROJECT_NAME (Tuist-managed)"
else
    echo "Project: $PROJECT_NAME | Scheme: $SCHEME"
fi
echo ""

# --- 1. Build (zero errors, zero warnings) ---
echo "1/4 Building..."
if [ "$USE_TUIST" = true ]; then
    # Discover app target schemes from Project.swift to build each separately.
    # `tuist build` (no scheme) fails on multi-platform projects, so we
    # build each app scheme individually and report per-scheme results.
    # App targets are identified by `product: .app` in the root manifest.
    APP_SCHEMES=""
    if [ -f "$PROJECT_DIR/Project.swift" ]; then
        APP_SCHEMES=$(grep -B5 'product: \.app,' "$PROJECT_DIR/Project.swift" \
            | grep 'name:' \
            | sed 's/.*name: *"\([^"]*\)".*/\1/' \
            | sort -u)
    fi

    BUILD_EXIT=0
    BUILD_OUTPUT=""
    if [ -n "$APP_SCHEMES" ]; then
        for scheme in $APP_SCHEMES; do
            SCHEME_OUTPUT=$(cd "$PROJECT_DIR" && tuist build "$scheme" 2>&1)
            SCHEME_EXIT=$?
            if [ $SCHEME_EXIT -ne 0 ]; then
                # Check if this is a "no suitable device" error (SDK not installed) — skip, not fail
                if echo "$SCHEME_OUTPUT" | grep -q "Could not find a suitable device"; then
                    BUILD_OUTPUT+="$scheme: SKIPPED (platform SDK not installed)\n"
                else
                    BUILD_EXIT=$SCHEME_EXIT
                    BUILD_OUTPUT+="$SCHEME_OUTPUT"$'\n'
                fi
            fi
        done
    else
        # Fallback: try unfiltered build
        BUILD_OUTPUT=$(cd "$PROJECT_DIR" && tuist build 2>&1)
        BUILD_EXIT=$?
    fi
else
    BUILD_OUTPUT=$(xcodebuild build \
        -project "$PROJECT" \
        -scheme "$SCHEME" \
        -destination "$DESTINATION" \
        -quiet \
        SWIFT_TREAT_WARNINGS_AS_ERRORS=YES \
        2>&1)
    BUILD_EXIT=$?
fi

if [ $BUILD_EXIT -eq 0 ]; then
    REPORT+="BUILD: PASS\n"
    PASSED=$((PASSED + 1))
else
    REPORT+="BUILD: FAIL\n"
    BUILD_ERRORS=$(echo "$BUILD_OUTPUT" | grep -E "error:|warning:" | grep -v "IDERunDestination" | grep -v "Using the first of multiple" | head -20)
    if [ -n "$BUILD_ERRORS" ]; then
        REPORT+="$BUILD_ERRORS\n"
    fi
    FAILED=$((FAILED + 1))
fi

# --- 2. SwiftFormat Lint ---
echo "2/4 Linting..."
if command -v swiftformat &>/dev/null; then
    FORMAT_OUTPUT=""
    FORMAT_EXIT=0
    for dir in "${FORMAT_DIRS[@]}"; do
        DIR_OUTPUT=$(swiftformat --lint "$dir" --exclude "**/Derived" 2>&1)
        DIR_EXIT=$?
        FORMAT_OUTPUT+="$DIR_OUTPUT"$'\n'
        if [ $DIR_EXIT -ne 0 ]; then
            FORMAT_EXIT=$DIR_EXIT
        fi
    done

    if [ $FORMAT_EXIT -eq 0 ]; then
        REPORT+="SWIFTFORMAT: PASS\n"
        PASSED=$((PASSED + 1))
    else
        REPORT+="SWIFTFORMAT: FAIL\n"
        FORMAT_ISSUES=$(echo "$FORMAT_OUTPUT" | grep -E "warning:|error:" | head -20)
        if [ -n "$FORMAT_ISSUES" ]; then
            REPORT+="$FORMAT_ISSUES\n"
        else
            REPORT+="$FORMAT_OUTPUT\n"
        fi
        FAILED=$((FAILED + 1))
    fi
else
    REPORT+="SWIFTFORMAT: SKIPPED (not installed)\n"
fi

# --- 3. CI Compatibility Lint (backtick identifiers) ---
# Commas in backtick function names (raw identifiers) compile locally but fail
# on CI runners with older Swift toolchains. Catch them before push.
BACKTICK_ISSUES=""
for dir in "${FORMAT_DIRS[@]}"; do
    MATCHES=$(grep -rn 'func `[^`]*,[^`]*`' "$dir" --include="*.swift" 2>/dev/null)
    if [ -n "$MATCHES" ]; then
        BACKTICK_ISSUES+="$MATCHES"$'\n'
    fi
done

if [ -n "$BACKTICK_ISSUES" ]; then
    REPORT+="CI COMPAT: FAIL\n"
    REPORT+="Commas in backtick identifiers break CI. Remove commas from these function names:\n"
    REPORT+="$(echo "$BACKTICK_ISSUES" | head -10)\n"
    FAILED=$((FAILED + 1))
else
    REPORT+="CI COMPAT: PASS\n"
    PASSED=$((PASSED + 1))
fi

# --- 4. Run Unit Tests ---
echo "3/4 Unit testing…"
if [ "$USE_TUIST" = true ]; then
    # Test each app scheme separately (same reason as build — multi-platform support).
    TEST_EXIT=0
    TEST_OUTPUT=""
    if [ -n "$APP_SCHEMES" ]; then
        for scheme in $APP_SCHEMES; do
            SCHEME_OUTPUT=$(cd "$PROJECT_DIR" && tuist test "$scheme" 2>&1)
            SCHEME_EXIT=$?
            if [ $SCHEME_EXIT -ne 0 ]; then
                # Skip "no suitable device" errors (SDK not installed)
                if echo "$SCHEME_OUTPUT" | grep -q "Could not find a suitable device"; then
                    TEST_OUTPUT+="$scheme tests: SKIPPED (platform SDK not installed)\n"
                else
                    TEST_EXIT=$SCHEME_EXIT
                    TEST_OUTPUT+="$SCHEME_OUTPUT"$'\n'
                fi
            fi
        done
    else
        # Fallback: try AllTests
        TEST_OUTPUT=$(cd "$PROJECT_DIR" && tuist test AllTests 2>&1)
        TEST_EXIT=$?
    fi
else
    TEST_OUTPUT=$(xcodebuild test \
        -project "$PROJECT" \
        -scheme "$SCHEME" \
        -destination "$DESTINATION" \
        -quiet \
        2>&1)
    TEST_EXIT=$?
fi

if [ $TEST_EXIT -eq 0 ]; then
    REPORT+="UNIT TESTS: PASS\n"
    PASSED=$((PASSED + 1))
else
    REPORT+="UNIT TESTS: FAIL\n"
    TEST_FAILURES=$(echo "$TEST_OUTPUT" | grep -E "failed|error:|Test Case.*FAIL" | grep -v "IDERunDestination" | grep -v "Using the first of multiple" | head -20)
    if [ -n "$TEST_FAILURES" ]; then
        REPORT+="  $TEST_FAILURES\n"
    fi
    FAILED=$((FAILED + 1))
fi

# --- 4. Run UI Tests (if they exist) ---
UI_TEST_EXIT=0
HAS_UI_TESTS=false

if [ "$USE_TUIST" = true ]; then
    # Look for UITests directories in the project
    UI_TEST_DIRS=$(find "$PROJECT_DIR" -path "*/UITests/*.swift" -not -path "*/Derived/*" 2>/dev/null | head -1)
    if [ -n "$UI_TEST_DIRS" ]; then
        HAS_UI_TESTS=true
        echo "4/4 UI testing…"
        # Find the workspace and UI test target names
        WORKSPACE=$(find "$PROJECT_DIR" -maxdepth 1 -name "*.xcworkspace" -print -quit 2>/dev/null)
        if [ -n "$WORKSPACE" ]; then
            # Discover UI test targets from xcodebuild
            UI_TEST_TARGETS=$(xcodebuild -list -workspace "$WORKSPACE" 2>/dev/null | grep -i "uitests" | xargs)
            if [ -n "$UI_TEST_TARGETS" ]; then
                # Build -only-testing args for each UI test target
                ONLY_TESTING_ARGS=""
                for target in $UI_TEST_TARGETS; do
                    ONLY_TESTING_ARGS="$ONLY_TESTING_ARGS -only-testing $target"
                done
                UI_TEST_OUTPUT=$(xcodebuild test \
                    -workspace "$WORKSPACE" \
                    -scheme "$PROJECT_NAME" \
                    -destination "$DESTINATION" \
                    $ONLY_TESTING_ARGS \
                    2>&1)
                UI_TEST_EXIT=$?
            fi
        fi
    fi
else
    # Standard Xcode project: xcodebuild test already runs both unit + UI tests
    HAS_UI_TESTS=false
fi

if [ "$HAS_UI_TESTS" = true ]; then
    if [ $UI_TEST_EXIT -eq 0 ]; then
        REPORT+="UI TESTS: PASS\n"
        PASSED=$((PASSED + 1))
    else
        REPORT+="UI TESTS: FAIL\n"
        UI_FAILURES=$(echo "$UI_TEST_OUTPUT" | grep -E "failed|error:|Test Case.*FAIL" | grep -v "IDERunDestination" | grep -v "Using the first of multiple" | head -20)
        if [ -n "$UI_FAILURES" ]; then
            REPORT+="  $UI_FAILURES\n"
        fi
        FAILED=$((FAILED + 1))
    fi
else
    if [ "$USE_TUIST" = true ]; then
        echo "4/4 UI testing… (no UI tests found, skipping)"
    fi
fi

# --- 5. Localization Warnings (Tuist projects only) ---
LOCALIZATION_WARNINGS=""
if [ "$USE_TUIST" = true ]; then
    # Check feature modules for missing Localizable.xcstrings
    for feature_dir in "$PROJECT_DIR"/Features/*/; do
        [ -d "$feature_dir" ] || continue
        feature_name=$(basename "$feature_dir")
        impl_sources="$feature_dir/Implementation/Sources"
        impl_resources="$feature_dir/Implementation/Resources"
        xcstrings_file="$impl_resources/Localizable.xcstrings"
        project_file="$feature_dir/Project.swift"

        # Skip if no Implementation/Sources (not a standard feature)
        [ -d "$impl_sources" ] || continue

        # Check 1: Sources exist with SwiftUI views but no xcstrings file
        if [ ! -f "$xcstrings_file" ]; then
            has_ui=$(grep -rl 'Text(\|Button(\|TextField(\|SecureField(\|\.navigationTitle(' "$impl_sources" 2>/dev/null | head -1)
            if [ -n "$has_ui" ]; then
                LOCALIZATION_WARNINGS+="  ⚠ $feature_name: has SwiftUI views but no Localizable.xcstrings in Implementation/Resources/\n"
            fi
        fi

        # Check 2: xcstrings exists but Resources not in buildableFolders
        if [ -f "$xcstrings_file" ] && [ -f "$project_file" ]; then
            resources_enabled=$(grep -E '^\s*"Implementation/Resources"' "$project_file" 2>/dev/null)
            if [ -z "$resources_enabled" ]; then
                LOCALIZATION_WARNINGS+="  ⚠ $feature_name: has Localizable.xcstrings but Implementation/Resources is commented out in Project.swift\n"
            fi
        fi
    done

    # Check App layer
    app_sources="$PROJECT_DIR/App/Sources"
    app_xcstrings="$PROJECT_DIR/App/Resources/Localizable.xcstrings"
    if [ -d "$app_sources" ] && [ ! -f "$app_xcstrings" ]; then
        has_ui=$(grep -rl 'Text(\|Button(\|TextField(\|Tab(' "$app_sources" 2>/dev/null | head -1)
        if [ -n "$has_ui" ]; then
            LOCALIZATION_WARNINGS+="  ⚠ App: has SwiftUI views but no Localizable.xcstrings in App/Resources/\n"
        fi
    fi
fi

if [ -n "$LOCALIZATION_WARNINGS" ]; then
    REPORT+="LOCALIZATION: WARNINGS\n$LOCALIZATION_WARNINGS"
else
    if [ "$USE_TUIST" = true ]; then
        REPORT+="LOCALIZATION: OK\n"
    fi
fi

# --- Output Report ---
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
TOTAL=$((PASSED + FAILED))
echo -e "QUALITY CHECK: $PASSED/$TOTAL passed"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "$REPORT"

if [ $FAILED -gt 0 ]; then
    echo "IMPORTANT: Fix the failing checks. Test failures indicate bugs in the code, not in the tests. Fix the code to match expected behavior."
    exit 1
fi
