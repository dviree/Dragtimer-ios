#!/usr/bin/env python3
"""Generate a standard two-target Xcode project without extra dependencies."""
from pathlib import Path
import hashlib
import json

root = Path(__file__).resolve().parents[1]
project = root / "Dragtimer.xcodeproj"
project.mkdir(exist_ok=True)
objects = {}

def ident(key):
    return hashlib.sha256(key.encode()).hexdigest()[:24].upper()

def add(key, isa, **fields):
    value = ident(key)
    objects[value] = {"isa": isa, **fields}
    return value

def quote(value):
    return json.dumps(str(value), ensure_ascii=False)

def dump(value, indent=0):
    tab="\t"*indent
    if isinstance(value, dict):
        return "{\n"+"".join(tab+"\t"+(k if k.replace("_","").isalnum() else quote(k))+" = "+dump(v,indent+1)+";\n" for k,v in value.items())+tab+"}"
    if isinstance(value, (list, tuple)):
        return "(\n"+"".join(tab+"\t"+dump(v,indent+1)+",\n" for v in value)+tab+")"
    return quote(value)

def file(path, kind):
    return add("file:"+path, "PBXFileReference", lastKnownFileType=kind, path=path, sourceTree="<group>")

def buildfile(target, ref, attrs=None):
    fields = {"fileRef":ref}
    if attrs: fields["settings"]={"ATTRIBUTES":attrs}
    return add("build:"+target+":"+ref,"PBXBuildFile",**fields)

def phase(target, kind, files, **extra):
    return add(target+":"+kind,"PBX"+kind+"BuildPhase",buildActionMask="2147483647",files=files,runOnlyForDeploymentPostprocessing="0",**extra)

def configs(key, base):
    cs=[]
    for name in ("Debug","Release"):
        settings={**base,"SWIFT_OPTIMIZATION_LEVEL":"-Onone" if name=="Debug" else "-O"}
        if name=="Debug": settings["SWIFT_ACTIVE_COMPILATION_CONDITIONS"]="DEBUG"
        cs.append(add(key+":"+name,"XCBuildConfiguration",buildSettings=settings,name=name))
    return add(key+":config","XCConfigurationList",buildConfigurations=cs,defaultConfigurationIsVisible="0",defaultConfigurationName="Release")

src_shared=[file(p,"sourcecode.swift") for p in ["Shared/WorkoutTimeline.swift","Shared/WorkoutAttributes.swift"]]
src_app=[file(p,"sourcecode.swift") for p in ["App/WorkoutModel.swift","App/DragtimerApp.swift"]]
src_widget=[file("LiveActivity/DragtimerLive.swift","sourcecode.swift")]
resources=[file("Icon60@2x.png","image.png"),file("Icon60@3x.png","image.png"),file("Generated/WorkoutCues.wav","audio.wav")]
plists=[file("Info.plist","text.plist.xml"),file("LiveActivity/Info.plist","text.plist.xml")]
app_product=add("product:app","PBXFileReference",explicitFileType="wrapper.application",includeInIndex="0",path="Dragtimer.app",sourceTree="BUILT_PRODUCTS_DIR")
widget_product=add("product:widget","PBXFileReference",explicitFileType="wrapper.app-extension",includeInIndex="0",path="DragtimerLive.appex",sourceTree="BUILT_PRODUCTS_DIR")
products=add("products","PBXGroup",children=[app_product,widget_product],name="Products",sourceTree="<group>")
group=add("mainGroup","PBXGroup",children=src_shared+src_app+src_widget+resources+plists+[products],sourceTree="<group>")
base={"SDKROOT":"iphoneos","SUPPORTED_PLATFORMS":"iphoneos iphonesimulator","IPHONEOS_DEPLOYMENT_TARGET":"16.2","SWIFT_VERSION":"5.0","TARGETED_DEVICE_FAMILY":"1","CLANG_ENABLE_MODULES":"YES","CODE_SIGN_STYLE":"Automatic","ENABLE_USER_SCRIPT_SANDBOXING":"YES"}
projconf=configs("project",base)
appconf=configs("app",{"PRODUCT_NAME":"Dragtimer","PRODUCT_MODULE_NAME":"Dragtimer","PRODUCT_BUNDLE_IDENTIFIER":"se.dviree.dragtimer","INFOPLIST_FILE":"Info.plist","GENERATE_INFOPLIST_FILE":"NO","LD_RUNPATH_SEARCH_PATHS":["$(inherited)","@executable_path/Frameworks"],"SKIP_INSTALL":"NO"})
widgetconf=configs("widget",{"PRODUCT_NAME":"DragtimerLive","PRODUCT_MODULE_NAME":"DragtimerLive","PRODUCT_BUNDLE_IDENTIFIER":"se.dviree.dragtimer.LiveActivity","INFOPLIST_FILE":"LiveActivity/Info.plist","GENERATE_INFOPLIST_FILE":"NO","APPLICATION_EXTENSION_API_ONLY":"YES","LD_RUNPATH_SEARCH_PATHS":["$(inherited)","@executable_path/Frameworks","@executable_path/../../Frameworks"],"SKIP_INSTALL":"YES","SWIFT_EMIT_LOC_STRINGS":"YES"})
widget_phases=[phase("widget","Sources",[buildfile("widget",x) for x in src_shared+src_widget]),phase("widget","Frameworks",[]),phase("widget","Resources",[])]
widget=add("target:widget","PBXNativeTarget",buildConfigurationList=widgetconf,buildPhases=widget_phases,buildRules=[],dependencies=[],name="DragtimerLive",productName="DragtimerLive",productReference=widget_product,productType="com.apple.product-type.app-extension")
proxy=add("widgetProxy","PBXContainerItemProxy",containerPortal=ident("project"),proxyType="1",remoteGlobalIDString=widget,remoteInfo="DragtimerLive")
dependency=add("widgetDep","PBXTargetDependency",target=widget,targetProxy=proxy)
app_phases=[phase("app","Sources",[buildfile("app",x) for x in src_shared+src_app]),phase("app","Frameworks",[]),phase("app","Resources",[buildfile("app",x) for x in resources]),phase("app","CopyFiles",[buildfile("embed",widget_product,["RemoveHeadersOnCopy","CodeSignOnCopy"])],dstPath="",dstSubfolderSpec="13",name="Embed App Extensions")]
app=add("target:app","PBXNativeTarget",buildConfigurationList=appconf,buildPhases=app_phases,buildRules=[],dependencies=[dependency],name="Dragtimer",productName="Dragtimer",productReference=app_product,productType="com.apple.product-type.application")
proj=add("project","PBXProject",attributes={"BuildIndependentTargetsInParallel":"YES","LastSwiftUpdateCheck":"1600","LastUpgradeCheck":"1600","TargetAttributes":{app:{"CreatedOnToolsVersion":"16.0"},widget:{"CreatedOnToolsVersion":"16.0"}}},buildConfigurationList=projconf,compatibilityVersion="Xcode 14.0",developmentRegion="sv",hasScannedForEncodings="0",knownRegions=["sv","en","Base"],mainGroup=group,productRefGroup=products,projectDirPath="",projectRoot="",targets=[app,widget])
data={"archiveVersion":"1","classes":{},"objectVersion":"56","objects":objects,"rootObject":proj}
(project/"project.pbxproj").write_text("// !$*UTF8*$!\n"+dump(data)+"\n")
scheme=project/"xcshareddata/xcschemes"
scheme.mkdir(parents=True,exist_ok=True)
(scheme/"Dragtimer.xcscheme").write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.7">
 <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
  <BuildActionEntries>
   <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">
    <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{app}" BuildableName="Dragtimer.app" BlueprintName="Dragtimer" ReferencedContainer="container:Dragtimer.xcodeproj"/>
   </BuildActionEntry>
  </BuildActionEntries>
 </BuildAction>
 <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB"/>
 <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0">
  <BuildableProductRunnable runnableDebuggingMode="0">
   <BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{app}" BuildableName="Dragtimer.app" BlueprintName="Dragtimer" ReferencedContainer="container:Dragtimer.xcodeproj"/>
  </BuildableProductRunnable>
 </LaunchAction>
 <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES"/>
 <AnalyzeAction buildConfiguration="Debug"/>
 <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
''')
