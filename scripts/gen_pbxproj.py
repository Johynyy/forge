#!/usr/bin/env python3
"""Erzeugt Forge.xcodeproj/project.pbxproj (Xcode 16+, synchronisierte Ordner)."""
import hashlib, sys, os

root = sys.argv[1]

def oid(name):
    return hashlib.md5(name.encode()).hexdigest()[:24].upper()

I = {k: oid(k) for k in """PROJECT MAINGROUP PRODUCTS SHARED IOSGRP WATCHGRP IOSPROD WATCHPROD
IOSTARGET WATCHTARGET IOSSRC IOSFW IOSRES WATCHSRC WATCHFW WATCHRES EMBED EMBEDFILE PROXY DEP
PROJCFG PROJDBG PROJREL IOSCFG IOSDBG IOSREL WATCHCFG WATCHDBG WATCHREL
WIDGETGRP WIDGETPROD WIDGETTARGET WIDGETSRC WIDGETFW WIDGETRES WIDGETCFG WIDGETDBG WIDGETREL
WEMBED WEMBEDFILE WPROXY WDEP
LAGRP IWGRP IWPROD IWTARGET IWSRC IWFW IWRES IWCFG IWDBG IWREL IWEMBED IWEMBEDFILE IWPROXY IWDEP""".split()}

common_proj = """				ALWAYS_SEARCH_USER_PATHS = NO;
				ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS = YES;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEVELOPMENT_TEAM = WAUS673ALB;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				ENABLE_USER_SCRIPT_SANDBOXING = YES;
				FORGE_BUNDLE_ID = ch.forgefit.app.k7q3;
				GCC_C_LANGUAGE_STANDARD = gnu17;
				IPHONEOS_DEPLOYMENT_TARGET = 17.0;
				LOCALIZATION_PREFERS_STRING_CATALOGS = YES;
				SWIFT_VERSION = 5.0;
				WATCHOS_DEPLOYMENT_TARGET = 10.0;"""

health_share = '"FORGE liest Puls und Kalorien, um deinen Tagesverbrauch und dein Training anzuzeigen."'
health_update = '"FORGE speichert deine Trainings als Krafttraining in Apple Health."'

def ios_settings(debug):
    return f"""				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;
				CODE_SIGN_ENTITLEMENTS = Config/Forge.entitlements;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				ENABLE_PREVIEWS = YES;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_FILE = "Config/Forge-Info.plist";
				INFOPLIST_KEY_CFBundleDisplayName = FORGE;
				INFOPLIST_KEY_LSApplicationCategoryType = "public.app-category.healthcare-fitness";
				INFOPLIST_KEY_NSCameraUsageDescription = "FORGE nutzt die Kamera, um Fotos von deinem Essen zu machen.";
				INFOPLIST_KEY_NSHealthShareUsageDescription = {health_share};
				INFOPLIST_KEY_NSHealthUpdateUsageDescription = {health_update};
				INFOPLIST_KEY_NSSupportsLiveActivities = YES;
				INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
				INFOPLIST_KEY_UILaunchScreen_Generation = YES;
				INFOPLIST_KEY_UISupportedInterfaceOrientations = UIInterfaceOrientationPortrait;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = "$(FORGE_BUNDLE_ID)";
				PRODUCT_NAME = "$(TARGET_NAME)";
				SDKROOT = iphoneos;
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SUPPORTS_MACCATALYST = NO;
				SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD = NO;
				SWIFT_EMIT_LOC_STRINGS = YES;
				TARGETED_DEVICE_FAMILY = 1;"""

def watch_settings(debug):
    return f"""				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;
				CODE_SIGN_ENTITLEMENTS = Config/ForgeWatch.entitlements;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				ENABLE_PREVIEWS = YES;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_FILE = "Config/ForgeWatch-Info.plist";
				INFOPLIST_KEY_CFBundleDisplayName = FORGE;
				INFOPLIST_KEY_NSHealthShareUsageDescription = {health_share};
				INFOPLIST_KEY_NSHealthUpdateUsageDescription = {health_update};
				INFOPLIST_KEY_UISupportedInterfaceOrientations = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown";
				INFOPLIST_KEY_WKCompanionAppBundleIdentifier = "$(FORGE_BUNDLE_ID)";
				INFOPLIST_KEY_WKRunsIndependentlyOfCompanionApp = NO;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = "$(FORGE_BUNDLE_ID).watchkitapp";
				PRODUCT_NAME = "$(TARGET_NAME)";
				SDKROOT = watchos;
				SKIP_INSTALL = YES;
				SWIFT_EMIT_LOC_STRINGS = YES;
				TARGETED_DEVICE_FAMILY = 4;"""

def widget_settings(debug):
    return """				APPLICATION_EXTENSION_API_ONLY = YES;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_FILE = "Config/ForgeWatchWidget-Info.plist";
				INFOPLIST_KEY_CFBundleDisplayName = FORGE;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
					"@executable_path/../../Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = "$(FORGE_BUNDLE_ID).watchkitapp.widget";
				PRODUCT_NAME = "$(TARGET_NAME)";
				SDKROOT = watchos;
				SKIP_INSTALL = YES;
				SWIFT_EMIT_LOC_STRINGS = YES;
				TARGETED_DEVICE_FAMILY = 4;"""

def ios_widget_settings(debug):
    return """				APPLICATION_EXTENSION_API_ONLY = YES;
				CODE_SIGN_ENTITLEMENTS = Config/ForgeWidgets.entitlements;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_FILE = "Config/ForgeWidgets-Info.plist";
				INFOPLIST_KEY_CFBundleDisplayName = FORGE;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
					"@executable_path/../../Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = "$(FORGE_BUNDLE_ID).widgets";
				PRODUCT_NAME = "$(TARGET_NAME)";
				SDKROOT = iphoneos;
				SKIP_INSTALL = YES;
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SWIFT_EMIT_LOC_STRINGS = YES;
				TARGETED_DEVICE_FAMILY = 1;"""

def cfg(id_, name, body):
    return f"""		{id_} /* {name} */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
{body}
			}};
			name = {name};
		}};"""

proj_dbg = common_proj + """
				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_TESTABILITY = YES;
				GCC_OPTIMIZATION_LEVEL = 0;
				ONLY_ACTIVE_ARCH = YES;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG $(inherited)";
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";"""
proj_rel = common_proj + """
				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				ENABLE_NS_ASSERTIONS = NO;
				SWIFT_COMPILATION_MODE = wholemodule;
				VALIDATE_PRODUCT = YES;"""

def phase(id_, isa, name):
    return f"""		{id_} /* {name} */ = {{
			isa = {isa};
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};"""

out = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 77;
	objects = {{

/* Begin PBXBuildFile section */
		{I['EMBEDFILE']} /* ForgeWatch.app in Embed Watch Content */ = {{isa = PBXBuildFile; fileRef = {I['WATCHPROD']} /* ForgeWatch.app */; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};
		{I['WEMBEDFILE']} /* ForgeWatchWidget.appex in Embed Foundation Extensions */ = {{isa = PBXBuildFile; fileRef = {I['WIDGETPROD']} /* ForgeWatchWidget.appex */; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};
		{I['IWEMBEDFILE']} /* ForgeWidgets.appex in Embed Foundation Extensions */ = {{isa = PBXBuildFile; fileRef = {I['IWPROD']} /* ForgeWidgets.appex */; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};
/* End PBXBuildFile section */

/* Begin PBXContainerItemProxy section */
		{I['PROXY']} /* PBXContainerItemProxy */ = {{
			isa = PBXContainerItemProxy;
			containerPortal = {I['PROJECT']} /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = {I['WATCHTARGET']};
			remoteInfo = ForgeWatch;
		}};
		{I['WPROXY']} /* PBXContainerItemProxy */ = {{
			isa = PBXContainerItemProxy;
			containerPortal = {I['PROJECT']} /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = {I['WIDGETTARGET']};
			remoteInfo = ForgeWatchWidget;
		}};
		{I['IWPROXY']} /* PBXContainerItemProxy */ = {{
			isa = PBXContainerItemProxy;
			containerPortal = {I['PROJECT']} /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = {I['IWTARGET']};
			remoteInfo = ForgeWidgets;
		}};
/* End PBXContainerItemProxy section */

/* Begin PBXCopyFilesBuildPhase section */
		{I['EMBED']} /* Embed Watch Content */ = {{
			isa = PBXCopyFilesBuildPhase;
			buildActionMask = 2147483647;
			dstPath = "$(CONTENTS_FOLDER_PATH)/Watch";
			dstSubfolderSpec = 16;
			files = (
				{I['EMBEDFILE']} /* ForgeWatch.app in Embed Watch Content */,
			);
			name = "Embed Watch Content";
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{I['WEMBED']} /* Embed Foundation Extensions */ = {{
			isa = PBXCopyFilesBuildPhase;
			buildActionMask = 2147483647;
			dstPath = "";
			dstSubfolderSpec = 13;
			files = (
				{I['WEMBEDFILE']} /* ForgeWatchWidget.appex in Embed Foundation Extensions */,
			);
			name = "Embed Foundation Extensions";
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{I['IWEMBED']} /* Embed Foundation Extensions */ = {{
			isa = PBXCopyFilesBuildPhase;
			buildActionMask = 2147483647;
			dstPath = "";
			dstSubfolderSpec = 13;
			files = (
				{I['IWEMBEDFILE']} /* ForgeWidgets.appex in Embed Foundation Extensions */,
			);
			name = "Embed Foundation Extensions";
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXCopyFilesBuildPhase section */

/* Begin PBXFileReference section */
		{I['IOSPROD']} /* Forge.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Forge.app; sourceTree = BUILT_PRODUCTS_DIR; }};
		{I['WATCHPROD']} /* ForgeWatch.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = ForgeWatch.app; sourceTree = BUILT_PRODUCTS_DIR; }};
		{I['WIDGETPROD']} /* ForgeWatchWidget.appex */ = {{isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = ForgeWatchWidget.appex; sourceTree = BUILT_PRODUCTS_DIR; }};
		{I['IWPROD']} /* ForgeWidgets.appex */ = {{isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = ForgeWidgets.appex; sourceTree = BUILT_PRODUCTS_DIR; }};
/* End PBXFileReference section */

/* Begin PBXFileSystemSynchronizedRootGroup section */
		{I['SHARED']} /* Shared */ = {{isa = PBXFileSystemSynchronizedRootGroup; path = Shared; sourceTree = "<group>"; }};
		{I['IOSGRP']} /* Forge */ = {{isa = PBXFileSystemSynchronizedRootGroup; path = Forge; sourceTree = "<group>"; }};
		{I['WATCHGRP']} /* ForgeWatch */ = {{isa = PBXFileSystemSynchronizedRootGroup; path = ForgeWatch; sourceTree = "<group>"; }};
		{I['WIDGETGRP']} /* ForgeWatchWidget */ = {{isa = PBXFileSystemSynchronizedRootGroup; path = ForgeWatchWidget; sourceTree = "<group>"; }};
		{I['LAGRP']} /* LiveActivityShared */ = {{isa = PBXFileSystemSynchronizedRootGroup; path = LiveActivityShared; sourceTree = "<group>"; }};
		{I['IWGRP']} /* ForgeWidgets */ = {{isa = PBXFileSystemSynchronizedRootGroup; path = ForgeWidgets; sourceTree = "<group>"; }};
/* End PBXFileSystemSynchronizedRootGroup section */

/* Begin PBXFrameworksBuildPhase section */
{phase(I['IOSFW'], 'PBXFrameworksBuildPhase', 'Frameworks')}
{phase(I['WATCHFW'], 'PBXFrameworksBuildPhase', 'Frameworks')}
{phase(I['WIDGETFW'], 'PBXFrameworksBuildPhase', 'Frameworks')}
{phase(I['IWFW'], 'PBXFrameworksBuildPhase', 'Frameworks')}
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		{I['MAINGROUP']} = {{
			isa = PBXGroup;
			children = (
				{I['SHARED']} /* Shared */,
				{I['IOSGRP']} /* Forge */,
				{I['WATCHGRP']} /* ForgeWatch */,
				{I['WIDGETGRP']} /* ForgeWatchWidget */,
				{I['IWGRP']} /* ForgeWidgets */,
				{I['LAGRP']} /* LiveActivityShared */,
				{I['PRODUCTS']} /* Products */,
			);
			sourceTree = "<group>";
		}};
		{I['PRODUCTS']} /* Products */ = {{
			isa = PBXGroup;
			children = (
				{I['IOSPROD']} /* Forge.app */,
				{I['WATCHPROD']} /* ForgeWatch.app */,
				{I['WIDGETPROD']} /* ForgeWatchWidget.appex */,
				{I['IWPROD']} /* ForgeWidgets.appex */,
			);
			name = Products;
			sourceTree = "<group>";
		}};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{I['IOSTARGET']} /* Forge */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {I['IOSCFG']} /* Build configuration list for PBXNativeTarget "Forge" */;
			buildPhases = (
				{I['IOSSRC']} /* Sources */,
				{I['IOSFW']} /* Frameworks */,
				{I['IOSRES']} /* Resources */,
				{I['EMBED']} /* Embed Watch Content */,
				{I['IWEMBED']} /* Embed Foundation Extensions */,
			);
			buildRules = (
			);
			dependencies = (
				{I['DEP']} /* PBXTargetDependency */,
				{I['IWDEP']} /* PBXTargetDependency */,
			);
			fileSystemSynchronizedGroups = (
				{I['SHARED']} /* Shared */,
				{I['IOSGRP']} /* Forge */,
				{I['LAGRP']} /* LiveActivityShared */,
			);
			name = Forge;
			packageProductDependencies = (
			);
			productName = Forge;
			productReference = {I['IOSPROD']} /* Forge.app */;
			productType = "com.apple.product-type.application";
		}};
		{I['WATCHTARGET']} /* ForgeWatch */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {I['WATCHCFG']} /* Build configuration list for PBXNativeTarget "ForgeWatch" */;
			buildPhases = (
				{I['WATCHSRC']} /* Sources */,
				{I['WATCHFW']} /* Frameworks */,
				{I['WATCHRES']} /* Resources */,
				{I['WEMBED']} /* Embed Foundation Extensions */,
			);
			buildRules = (
			);
			dependencies = (
				{I['WDEP']} /* PBXTargetDependency */,
			);
			fileSystemSynchronizedGroups = (
				{I['SHARED']} /* Shared */,
				{I['WATCHGRP']} /* ForgeWatch */,
			);
			name = ForgeWatch;
			packageProductDependencies = (
			);
			productName = ForgeWatch;
			productReference = {I['WATCHPROD']} /* ForgeWatch.app */;
			productType = "com.apple.product-type.application";
		}};
		{I['WIDGETTARGET']} /* ForgeWatchWidget */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {I['WIDGETCFG']} /* Build configuration list for PBXNativeTarget "ForgeWatchWidget" */;
			buildPhases = (
				{I['WIDGETSRC']} /* Sources */,
				{I['WIDGETFW']} /* Frameworks */,
				{I['WIDGETRES']} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			fileSystemSynchronizedGroups = (
				{I['WIDGETGRP']} /* ForgeWatchWidget */,
			);
			name = ForgeWatchWidget;
			packageProductDependencies = (
			);
			productName = ForgeWatchWidget;
			productReference = {I['WIDGETPROD']} /* ForgeWatchWidget.appex */;
			productType = "com.apple.product-type.app-extension";
		}};
		{I['IWTARGET']} /* ForgeWidgets */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {I['IWCFG']} /* Build configuration list for PBXNativeTarget "ForgeWidgets" */;
			buildPhases = (
				{I['IWSRC']} /* Sources */,
				{I['IWFW']} /* Frameworks */,
				{I['IWRES']} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			fileSystemSynchronizedGroups = (
				{I['IWGRP']} /* ForgeWidgets */,
				{I['LAGRP']} /* LiveActivityShared */,
			);
			name = ForgeWidgets;
			packageProductDependencies = (
			);
			productName = ForgeWidgets;
			productReference = {I['IWPROD']} /* ForgeWidgets.appex */;
			productType = "com.apple.product-type.app-extension";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{I['PROJECT']} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1600;
				LastUpgradeCheck = 1600;
				TargetAttributes = {{
					{I['IOSTARGET']} = {{
						CreatedOnToolsVersion = 16.0;
					}};
					{I['WATCHTARGET']} = {{
						CreatedOnToolsVersion = 16.0;
					}};
					{I['WIDGETTARGET']} = {{
						CreatedOnToolsVersion = 16.0;
					}};
					{I['IWTARGET']} = {{
						CreatedOnToolsVersion = 16.0;
					}};
				}};
			}};
			buildConfigurationList = {I['PROJCFG']} /* Build configuration list for PBXProject "Forge" */;
			developmentRegion = de;
			hasScannedForEncodings = 0;
			knownRegions = (
				de,
				Base,
			);
			mainGroup = {I['MAINGROUP']};
			minimizedProjectReferenceProxies = 1;
			preferredProjectObjectVersion = 77;
			productRefGroup = {I['PRODUCTS']} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{I['IOSTARGET']} /* Forge */,
				{I['WATCHTARGET']} /* ForgeWatch */,
				{I['WIDGETTARGET']} /* ForgeWatchWidget */,
				{I['IWTARGET']} /* ForgeWidgets */,
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
{phase(I['IOSRES'], 'PBXResourcesBuildPhase', 'Resources')}
{phase(I['WATCHRES'], 'PBXResourcesBuildPhase', 'Resources')}
{phase(I['WIDGETRES'], 'PBXResourcesBuildPhase', 'Resources')}
{phase(I['IWRES'], 'PBXResourcesBuildPhase', 'Resources')}
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
{phase(I['IOSSRC'], 'PBXSourcesBuildPhase', 'Sources')}
{phase(I['WATCHSRC'], 'PBXSourcesBuildPhase', 'Sources')}
{phase(I['WIDGETSRC'], 'PBXSourcesBuildPhase', 'Sources')}
{phase(I['IWSRC'], 'PBXSourcesBuildPhase', 'Sources')}
/* End PBXSourcesBuildPhase section */

/* Begin PBXTargetDependency section */
		{I['DEP']} /* PBXTargetDependency */ = {{
			isa = PBXTargetDependency;
			target = {I['WATCHTARGET']} /* ForgeWatch */;
			targetProxy = {I['PROXY']} /* PBXContainerItemProxy */;
		}};
		{I['WDEP']} /* PBXTargetDependency */ = {{
			isa = PBXTargetDependency;
			target = {I['WIDGETTARGET']} /* ForgeWatchWidget */;
			targetProxy = {I['WPROXY']} /* PBXContainerItemProxy */;
		}};
		{I['IWDEP']} /* PBXTargetDependency */ = {{
			isa = PBXTargetDependency;
			target = {I['IWTARGET']} /* ForgeWidgets */;
			targetProxy = {I['IWPROXY']} /* PBXContainerItemProxy */;
		}};
/* End PBXTargetDependency section */

/* Begin XCBuildConfiguration section */
{cfg(I['PROJDBG'], 'Debug', proj_dbg)}
{cfg(I['PROJREL'], 'Release', proj_rel)}
{cfg(I['IOSDBG'], 'Debug', ios_settings(True))}
{cfg(I['IOSREL'], 'Release', ios_settings(False))}
{cfg(I['WATCHDBG'], 'Debug', watch_settings(True))}
{cfg(I['WATCHREL'], 'Release', watch_settings(False))}
{cfg(I['WIDGETDBG'], 'Debug', widget_settings(True))}
{cfg(I['WIDGETREL'], 'Release', widget_settings(False))}
{cfg(I['IWDBG'], 'Debug', ios_widget_settings(True))}
{cfg(I['IWREL'], 'Release', ios_widget_settings(False))}
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{I['PROJCFG']} /* Build configuration list for PBXProject "Forge" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{I['PROJDBG']} /* Debug */,
				{I['PROJREL']} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{I['IOSCFG']} /* Build configuration list for PBXNativeTarget "Forge" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{I['IOSDBG']} /* Debug */,
				{I['IOSREL']} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{I['WATCHCFG']} /* Build configuration list for PBXNativeTarget "ForgeWatch" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{I['WATCHDBG']} /* Debug */,
				{I['WATCHREL']} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{I['WIDGETCFG']} /* Build configuration list for PBXNativeTarget "ForgeWatchWidget" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{I['WIDGETDBG']} /* Debug */,
				{I['WIDGETREL']} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{I['IWCFG']} /* Build configuration list for PBXNativeTarget "ForgeWidgets" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{I['IWDBG']} /* Debug */,
				{I['IWREL']} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */
	}};
	rootObject = {I['PROJECT']} /* Project object */;
}}
"""

os.makedirs(os.path.join(root, "Forge.xcodeproj"), exist_ok=True)
open(os.path.join(root, "Forge.xcodeproj/project.pbxproj"), "w").write(out)

def scheme(name, target_id, product):
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "1600" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES" buildForArchiving = "YES" buildForAnalyzing = "YES">
            <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{target_id}" BuildableName = "{product}" BlueprintName = "{name}" ReferencedContainer = "container:Forge.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv = "YES" shouldAutocreateTestPlan = "YES">
   </TestAction>
   <LaunchAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "" selectedLauncherIdentifier = "Xcode.IDEFoundation.Launcher.PosixSpawn" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{target_id}" BuildableName = "{product}" BlueprintName = "{name}" ReferencedContainer = "container:Forge.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration = "Release" shouldUseLaunchSchemeArgsEnv = "YES" savedToolIdentifier = "" useCustomWorkingDirectory = "NO" debugDocumentVersioning = "YES">
   </ProfileAction>
   <AnalyzeAction buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""

sd = os.path.join(root, "Forge.xcodeproj/xcshareddata/xcschemes")
os.makedirs(sd, exist_ok=True)
open(os.path.join(sd, "Forge.xcscheme"), "w").write(scheme("Forge", I['IOSTARGET'], "Forge.app"))
open(os.path.join(sd, "ForgeWatch.xcscheme"), "w").write(scheme("ForgeWatch", I['WATCHTARGET'], "ForgeWatch.app"))
print("ok")
