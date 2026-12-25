#!/usr/bin/env python3
"""Generate BemoPlay.xcodeproj (project.pbxproj + shared scheme) from the file tree.

Kept in the repo so the project can be regenerated after adding files without
hand-editing a 700 line pbxproj. Usage: python3 Tools/gen_xcodeproj.py
"""
import hashlib
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP = "BemoPlay"
TESTS = "BemoPlayTests"
UITESTS = "BemoPlayUITests"
BUNDLE_ID = "com.bemo.play.ios"
DEPLOYMENT = "16.0"


def uid(*parts):
    digest = hashlib.md5("::".join(parts).encode("utf-8")).hexdigest().upper()
    return digest[:24]


def collect(folder, extensions):
    found = []
    base = os.path.join(ROOT, folder)
    for dirpath, dirnames, filenames in os.walk(base):
        dirnames.sort()
        # An asset catalog is a directory but must be treated as one resource file.
        for name in list(dirnames):
            if os.path.splitext(name)[1] in extensions:
                found.append(os.path.relpath(os.path.join(dirpath, name), ROOT))
                dirnames.remove(name)
        for name in sorted(filenames):
            if os.path.splitext(name)[1] in extensions:
                rel = os.path.relpath(os.path.join(dirpath, name), ROOT)
                found.append(rel)
    return found


def group_tree(paths, root_name):
    """Build a nested dict describing the folder structure for PBXGroup entries."""
    tree = {}
    for path in paths:
        parts = path.split(os.sep)
        node = tree
        for part in parts[1:-1]:
            node = node.setdefault(part, {})
        node.setdefault("__files__", []).append(parts[-1])
    return tree


class Project:
    def __init__(self):
        self.file_refs = {}      # path -> uid
        self.build_files = {}    # (target, path) -> uid
        self.groups = {}         # name -> uid
        self.objects = []

    def file_ref(self, path, kind="sourcecode.swift", extra=""):
        if path in self.file_refs:
            return self.file_refs[path]
        key = uid("fileref", path)
        self.file_refs[path] = key
        name = os.path.basename(path)
        self.objects.append(
            f'\t\t{key} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = {kind}; '
            f'name = "{name}"; path = "{name}"; sourceTree = "<group>"; {extra}}};'
        )
        return key

    def build_file(self, target, path, kind="sourcecode.swift"):
        key = uid("buildfile", target, path)
        self.build_files[(target, path)] = key
        ref = self.file_ref(path, kind)
        name = os.path.basename(path)
        self.objects.append(
            f'\t\t{key} /* {name} in {target} */ = {{isa = PBXBuildFile; fileRef = {ref} /* {name} */; }};'
        )
        return key


def main():
    app_swift = collect(APP, {".swift"})
    app_assets = collect(APP, {".xcassets"})
    app_strings = collect(APP, {".strings"})
    app_plist = [os.path.join(APP, "Resources", "Info.plist")]
    test_swift = collect(TESTS, {".swift"})
    uitest_swift = collect(UITESTS, {".swift"})

    project = Project()

    # Build phases content
    for path in app_swift:
        project.build_file(APP, path)
    for path in app_strings:
        project.build_file(APP, path, "text.plist.strings")
    for path in app_assets:
        project.build_file(APP, path, "folder.assetcatalog")
    for path in test_swift:
        project.build_file(TESTS, path)
    # The unit tests compile the app sources into their own bundle instead of using
    # `@testable import` (the generated project does not emit an importable app
    # module). The @main entry point is left out so the bundle has no main symbol.
    for path in app_swift:
        if os.path.basename(path) == "BemoPlayApp.swift":
            continue
        project.build_file(TESTS, path)
    for path in uitest_swift:
        project.build_file(UITESTS, path)

    # Groups
    def group_entries(paths, root_name):
        tree = group_tree(paths, root_name)
        lines = []

        def walk(node, depth_name, parent_key):
            for name, child in sorted(node.items()):
                if name == "__files__":
                    for filename in child:
                        rel = os.path.join(depth_name, filename)
                        ref = project.file_ref(rel, kind_for(rel))
                        lines.append((depth_name, filename, ref))
                else:
                    rel = os.path.join(depth_name, name)
                    lines.append((depth_name, name + "/", None))
                    walk(child, rel, None)

        return tree

    def kind_for(rel):
        ext = os.path.splitext(rel)[1]
        return {
            ".swift": "sourcecode.swift",
            ".strings": "text.plist.strings",
            ".xcassets": "folder.assetcatalog",
            ".plist": "text.plist.xml",
        }.get(ext, "text")

    # Simpler approach: one flat group per folder with nested groups
    def is_group_directory(relative):
        base = os.path.basename(relative)
        if base.endswith(".xcassets") or base.endswith(".bundle") or base.endswith(".xcodeproj"):
            return False
        return os.path.isdir(os.path.join(ROOT, relative))

    groups_spec = []
    def add_group(path_prefix, name, children, is_main=False):
        key = uid("group", path_prefix)
        project.groups[path_prefix] = key
        child_keys = []
        subdirs = {}
        files = []
        for child in children:
            full = os.path.join(path_prefix, child) if path_prefix else child
            if is_group_directory(full):
                subdirs.setdefault(child, full)
            else:
                files.append(full)
        for child_name, full in sorted(subdirs.items()):
            child_key = add_group(full, child_name, os.listdir(os.path.join(ROOT, full)))
            child_keys.append((child_key, child_name))
        for full in sorted(files):
            child_keys.append((project.file_ref(full, kind_for(full)), os.path.basename(full)))
        entries = "".join(f'\t\t\t\t{k} /* {n} */,\n' for k, n in child_keys)
        project.objects.append(
            f'\t\t{key} /* {name} */ = {{isa = PBXGroup; children = (\n{entries}\t\t\t); path = "{name}"; sourceTree = "<group>"; }};'
        )
        return key

    app_group = add_group(APP, APP, os.listdir(os.path.join(ROOT, APP)))
    test_group = add_group(TESTS, TESTS, os.listdir(os.path.join(ROOT, TESTS)))
    uitest_group = add_group(UITESTS, UITESTS, os.listdir(os.path.join(ROOT, UITESTS)))
    tools_group = add_group("Tools", "Tools", os.listdir(os.path.join(ROOT, "Tools")))

    # Products group
    products_key = uid("group", "Products")
    app_product = uid("product", APP)
    test_product = uid("product", TESTS)
    uitest_product = uid("product", UITESTS)
    project.objects.append(
        f'\t\t{products_key} /* Products */ = {{isa = PBXGroup; children = (\n'
        f'\t\t\t\t{app_product} /* {APP}.app */,\n'
        f'\t\t\t\t{test_product} /* {TESTS}.xctest */,\n'
        f'\t\t\t\t{uitest_product} /* {UITESTS}.xctest */,\n'
        f'\t\t\t); name = Products; sourceTree = "<group>"; }};'
    )
    project.objects.append(
        f'\t\t{app_product} /* {APP}.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; '
        f'includeInIndex = 0; path = "{APP}.app"; sourceTree = BUILT_PRODUCTS_DIR; }};'
    )
    project.objects.append(
        f'\t\t{test_product} /* {TESTS}.xctest */ = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; '
        f'includeInIndex = 0; path = "{TESTS}.xctest"; sourceTree = BUILT_PRODUCTS_DIR; }};'
    )
    project.objects.append(
        f'\t\t{uitest_product} /* {UITESTS}.xctest */ = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; '
        f'includeInIndex = 0; path = "{UITESTS}.xctest"; sourceTree = BUILT_PRODUCTS_DIR; }};'
    )

    main_group = uid("group", "root")
    project.objects.append(
        f'\t\t{main_group} = {{isa = PBXGroup; children = (\n'
        f'\t\t\t\t{app_group} /* {APP} */,\n'
        f'\t\t\t\t{test_group} /* {TESTS} */,\n'
        f'\t\t\t\t{uitest_group} /* {UITESTS} */,\n'
        f'\t\t\t\t{tools_group} /* Tools */,\n'
        f'\t\t\t\t{products_key} /* Products */,\n'
        f'\t\t\t); sourceTree = "<group>"; }};'
    )

    def phase(target, kind, files, phase_name):
        key = uid("phase", target, kind)
        entries = "".join(
            f'\t\t\t\t{project.build_files[(target, f)]} /* {os.path.basename(f)} in {target} */,\n'
            for f in files if (target, f) in project.build_files
        )
        isa = {
            "sources": "PBXSourcesBuildPhase",
            "resources": "PBXResourcesBuildPhase",
            "frameworks": "PBXFrameworksBuildPhase",
        }[kind]
        project.objects.append(
            f'\t\t{key} /* {phase_name} */ = {{isa = {isa}; buildActionMask = 2147483647; files = (\n'
            f'{entries}\t\t\t); runOnlyForDeploymentPostprocessing = 0; }};'
        )
        return key

    app_sources = phase(APP, "sources", app_swift, "Sources")
    app_resources = phase(APP, "resources", app_strings + app_assets, "Resources")
    app_frameworks = phase(APP, "frameworks", [], "Frameworks")
    for path in app_strings:
        project.build_file(TESTS, path, "text.plist.strings")
    test_sources = phase(TESTS, "sources", test_swift + [p for p in app_swift if (TESTS, p) in project.build_files], "Sources")
    test_resources = phase(TESTS, "resources", app_strings, "Resources")
    test_frameworks = phase(TESTS, "frameworks", [], "Frameworks")
    uitest_sources = phase(UITESTS, "sources", uitest_swift, "Sources")
    uitest_frameworks = phase(UITESTS, "frameworks", [], "Frameworks")

    # Targets
    app_target = uid("target", APP)
    test_target = uid("target", TESTS)
    uitest_target = uid("target", UITESTS)

    test_dependency = uid("dependency", TESTS)
    uitest_dependency = uid("dependency", UITESTS)
    test_proxy = uid("proxy", TESTS)
    uitest_proxy = uid("proxy", UITESTS)

    project.objects.append(
        f'\t\t{test_dependency} = {{isa = PBXTargetDependency; target = {app_target} /* {APP} */; '
        f'targetProxy = {test_proxy}; }};'
    )
    project.objects.append(
        f'\t\t{uitest_dependency} = {{isa = PBXTargetDependency; target = {app_target} /* {APP} */; '
        f'targetProxy = {uitest_proxy}; }};'
    )
    project.objects.append(
        f'\t\t{test_proxy} = {{isa = PBXContainerItemProxy; containerPortal = PROJECT_OBJECT; proxyType = 1; '
        f'remoteGlobalIDString = {app_target}; remoteInfo = {APP}; }};'
    )
    project.objects.append(
        f'\t\t{uitest_proxy} = {{isa = PBXContainerItemProxy; containerPortal = PROJECT_OBJECT; proxyType = 1; '
        f'remoteGlobalIDString = {app_target}; remoteInfo = {APP}; }};'
    )

    project.objects.append(
        f'\t\t{app_target} /* {APP} */ = {{isa = PBXNativeTarget; buildConfigurationList = {uid("configlist", APP)}; '
        f'buildPhases = ({app_sources}, {app_frameworks}, {app_resources},); buildRules = (); dependencies = (); '
        f'name = {APP}; productName = {APP}; productReference = {app_product}; productType = "com.apple.product-type.application"; }};'
    )
    project.objects.append(
        f'\t\t{test_target} /* {TESTS} */ = {{isa = PBXNativeTarget; buildConfigurationList = {uid("configlist", TESTS)}; '
        f'buildPhases = ({test_sources}, {test_frameworks}, {test_resources},); buildRules = (); dependencies = ({test_dependency},); '
        f'name = {TESTS}; productName = {TESTS}; productReference = {test_product}; '
        f'productType = "com.apple.product-type.bundle.unit-test"; }};'
    )
    project.objects.append(
        f'\t\t{uitest_target} /* {UITESTS} */ = {{isa = PBXNativeTarget; buildConfigurationList = {uid("configlist", UITESTS)}; '
        f'buildPhases = ({uitest_sources}, {uitest_frameworks},); buildRules = (); dependencies = ({uitest_dependency},); '
        f'name = {UITESTS}; productName = {UITESTS}; productReference = {uitest_product}; '
        f'productType = "com.apple.product-type.bundle.ui-testing"; }};'
    )

    # Build configurations
    def settings_app(name, debug):
        base = {
            "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
            "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
            "CODE_SIGN_STYLE": "Automatic",
            "CURRENT_PROJECT_VERSION": "1",
            "ENABLE_PREVIEWS": "YES",
            "GENERATE_INFOPLIST_FILE": "NO",
            "INFOPLIST_FILE": f"{APP}/Resources/Info.plist",
            "INFOPLIST_KEY_CFBundleDisplayName": "Bemo Play",
            "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents": "YES",
            "LD_RUNPATH_SEARCH_PATHS": '"$(inherited) @executable_path/Frameworks"',
            "MARKETING_VERSION": "1.0.0",
            "PRODUCT_BUNDLE_IDENTIFIER": BUNDLE_ID,
            "PRODUCT_NAME": '"$(TARGET_NAME)"',
            "SWIFT_EMIT_LOC_STRINGS": "NO",
            "SWIFT_VERSION": "5.0",
            "TARGETED_DEVICE_FAMILY": "1",
            "IPHONEOS_DEPLOYMENT_TARGET": DEPLOYMENT,
        }
        if debug:
            base.update({
                "DEBUG_INFORMATION_FORMAT": "dwarf",
                "ENABLE_TESTABILITY": "YES",
                "GCC_OPTIMIZATION_LEVEL": "0",
                "ONLY_ACTIVE_ARCH": "YES",
                "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG",
                "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
            })
        else:
            base.update({
                "DEBUG_INFORMATION_FORMAT": '"dwarf-with-dsym"',
                "SWIFT_COMPILATION_MODE": "wholemodule",
                "SWIFT_OPTIMIZATION_LEVEL": "-O",
                "VALIDATE_PRODUCT": "YES",
            })
        return base

    def settings_test(name, debug):
        base = {
            "BUNDLE_LOADER": '"$(TEST_HOST)"',
            "CODE_SIGN_STYLE": "Automatic",
            "GENERATE_INFOPLIST_FILE": "YES",
            "PRODUCT_BUNDLE_IDENTIFIER": f"{BUNDLE_ID}.{name.lower()}",
            "PRODUCT_NAME": '"$(TARGET_NAME)"',
            "SWIFT_VERSION": "5.0",
            "TARGETED_DEVICE_FAMILY": "1",
            "IPHONEOS_DEPLOYMENT_TARGET": DEPLOYMENT,
            "TEST_HOST": f'"$(BUILT_PRODUCTS_DIR)/{APP}.app/{APP}"',
        }
        if not debug:
            base["SWIFT_COMPILATION_MODE"] = "wholemodule"
        return base

    def settings_uitest(name, debug):
        base = {
            "CODE_SIGN_STYLE": "Automatic",
            "GENERATE_INFOPLIST_FILE": "YES",
            "PRODUCT_BUNDLE_IDENTIFIER": f"{BUNDLE_ID}.{name.lower()}",
            "PRODUCT_NAME": '"$(TARGET_NAME)"',
            "SWIFT_VERSION": "5.0",
            "TARGETED_DEVICE_FAMILY": "1",
            "IPHONEOS_DEPLOYMENT_TARGET": DEPLOYMENT,
            "TEST_TARGET_NAME": APP,
        }
        if not debug:
            base["SWIFT_COMPILATION_MODE"] = "wholemodule"
        return base

    def quote(value):
        text = str(value)
        if text.startswith('"') and text.endswith('"'):
            return text
        if any(character in text for character in " \t/:"):
            return '"' + text + '"'
        return text

    def emit_config(target, name, settings, debug):
        key = uid("config", target, name)
        body = "".join(f'\t\t\t\t{k} = {quote(v)};\n' for k, v in sorted(settings.items()))
        project.objects.append(
            f'\t\t{key} /* {name} */ = {{isa = XCBuildConfiguration; buildSettings = {{\n{body}\t\t\t}}; name = {name}; }};'
        )
        return key

    configs = {}
    for target, settings_fn in ((APP, settings_app), (TESTS, settings_test), (UITESTS, settings_uitest)):
        debug_key = emit_config(target, "Debug", settings_fn(target, True), True)
        release_key = emit_config(target, "Release", settings_fn(target, False), False)
        configs[target] = (debug_key, release_key)
        project.objects.append(
            f'\t\t{uid("configlist", target)} /* Build configuration list for PBXNativeTarget "{target}" */ = '
            f'{{isa = XCConfigurationList; buildConfigurations = ({debug_key}, {release_key},); '
            f'defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; }};'
        )

    # Project-level configuration
    project_debug = emit_config("project", "Debug", {
        "ALWAYS_SEARCH_USER_PATHS": "NO",
        "CLANG_ENABLE_MODULES": "YES",
        "CLANG_ENABLE_OBJC_ARC": "YES",
        "COPY_PHASE_STRIP": "NO",
        "ENABLE_STRICT_OBJC_MSGSEND": "YES",
        "GCC_C_LANGUAGE_STANDARD": "gnu11",
        "GCC_NO_COMMON_BLOCKS": "YES",
        "IPHONEOS_DEPLOYMENT_TARGET": DEPLOYMENT,
        "SDKROOT": "iphoneos",
        "SWIFT_VERSION": "5.0",
    }, True)
    project_release = emit_config("project", "Release", {
        "ALWAYS_SEARCH_USER_PATHS": "NO",
        "CLANG_ENABLE_MODULES": "YES",
        "CLANG_ENABLE_OBJC_ARC": "YES",
        "ENABLE_NS_ASSERTIONS": "NO",
        "ENABLE_STRICT_OBJC_MSGSEND": "YES",
        "GCC_C_LANGUAGE_STANDARD": "gnu11",
        "GCC_NO_COMMON_BLOCKS": "YES",
        "IPHONEOS_DEPLOYMENT_TARGET": DEPLOYMENT,
        "SDKROOT": "iphoneos",
        "SWIFT_VERSION": "5.0",
    }, False)
    project.objects.append(
        f'\t\t{uid("configlist", "project")} /* Build configuration list for PBXProject "{APP}" */ = '
        f'{{isa = XCConfigurationList; buildConfigurations = ({project_debug}, {project_release},); '
        f'defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; }};'
    )

    project_object = uid("project", "root")
    project.objects.append(
        f'\t\t{project_object} /* Project object */ = {{isa = PBXProject; attributes = {{'
        f'BuildIndependentTargetsInParallel = 1; LastSwiftUpdateCheck = 1600; LastUpgradeCheck = 1600; '
        f'TargetAttributes = {{ {app_target} = {{CreatedOnToolsVersion = 16.0; }}; '
        f'{test_target} = {{CreatedOnToolsVersion = 16.0; TestTargetID = {app_target}; }}; '
        f'{uitest_target} = {{CreatedOnToolsVersion = 16.0; TestTargetID = {app_target}; }}; }}; }}; '
        f'buildConfigurationList = {uid("configlist", "project")}; compatibilityVersion = "Xcode 14.0"; '
        f'developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, ar, Base,); '
        f'mainGroup = {main_group}; productRefGroup = {products_key} /* Products */; '
        f'projectDirPath = ""; projectRoot = ""; targets = ({app_target}, {test_target}, {uitest_target},); }};'
    )

    body = "\n".join(project.objects).replace("PROJECT_OBJECT", project_object)
    content = (
        "// !$*UTF8*$!\n"
        "{\n"
        "\tarchiveVersion = 1;\n"
        "\tclasses = {\n\t};\n"
        "\tobjectVersion = 56;\n"
        f"\tobjects = {{\n{body}\n\t}};\n"
        f"\trootObject = {project_object} /* Project object */;\n"
        "}\n"
    )

    proj_dir = os.path.join(ROOT, f"{APP}.xcodeproj")
    os.makedirs(os.path.join(proj_dir, "xcshareddata", "xcschemes"), exist_ok=True)
    with open(os.path.join(proj_dir, "project.pbxproj"), "w") as handle:
        handle.write(content)

    scheme = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "1600" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES" buildForArchiving = "YES" buildForAnalyzing = "YES">
            <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{app_target}" BuildableName = "{APP}.app" BlueprintName = "{APP}" ReferencedContainer = "container:{APP}.xcodeproj"/>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
         <TestableReference skipped = "NO">
            <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{test_target}" BuildableName = "{TESTS}.xctest" BlueprintName = "{TESTS}" ReferencedContainer = "container:{APP}.xcodeproj"/>
         </TestableReference>
         <TestableReference skipped = "NO">
            <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{uitest_target}" BuildableName = "{UITESTS}.xctest" BlueprintName = "{UITESTS}" ReferencedContainer = "container:{APP}.xcodeproj"/>
         </TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{app_target}" BuildableName = "{APP}.app" BlueprintName = "{APP}" ReferencedContainer = "container:{APP}.xcodeproj"/>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration = "Release" shouldUseLaunchSchemeArgsEnv = "YES" savedToolIdentifier = "" useCustomWorkingDirectory = "NO" debugDocumentVersioning = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{app_target}" BuildableName = "{APP}.app" BlueprintName = "{APP}" ReferencedContainer = "container:{APP}.xcodeproj"/>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration = "Debug"/>
   <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES"/>
</Scheme>
"""
    with open(os.path.join(proj_dir, "xcshareddata", "xcschemes", f"{APP}.xcscheme"), "w") as handle:
        handle.write(scheme)

    print(f"wrote {proj_dir}")
    print(f"app swift files: {len(app_swift)}, tests: {len(test_swift)}, uitests: {len(uitest_swift)}")


if __name__ == "__main__":
    sys.exit(main())
